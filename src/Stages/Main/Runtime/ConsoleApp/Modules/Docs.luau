--[[
  the interactive in-console documentation viewer opened by every '?' button in blur v1 ,
  holds all 25 topics with live miniature previews and merges Core.LocaleDocs +
  Core.LocaleDocsExtra so everything renders in the player's selected language
]]
local runService = game:GetService('RunService')

local docs = {}

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col
	s.Thickness = thick or 1.5
	s.Transparency = trans or 0.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local PAGES = {
	{
		id = 'overview',
		title = '1. Overview & Setup',
		where = 'Workspace.Blur -> Stages.Main.Config.Settings',
		summary = 'Architecture, Settings configuration, Whitelist permissions, StreamingEnabled, and Map Snapshot.',
		keywords = 'setup settings whitelist config architecture streaming snapshot map',
		widget = 'overview',
		sections = {
			{
				h = 'Folder Structure & Modules',
				b = table.concat({
					'- Workspace.Blur.Core: Palette, Theme, FixtureSpecs, PyroCatalog, LaserPresetCatalog, DefaultShow, LocaleExtra/LocaleDocs, and Bootstrap.',
					'- Workspace.Blur.Stages.Main.Config.Settings: Whitelist (public, users, group, gamepass, asset), showfile name, autosave, beams, wallpaper, and default language.',
					'- Workspace.Blur.Stages.Main.Rig: Holds main, hoist, pyro, and fireworks folders.',
					'- Client BlurPools: Created automatically on each client (`Workspace.BlurPools`) for floor gobo/light projection SurfaceGuis.',
				}, '\n'),
			},
			{
				h = 'StreamingEnabled, Map Snapshot & Whitelist',
				b = table.concat({
					'- Core.Bootstrap sets ModelStreamingMode = Persistent directly on fixture and hoist models inside Rig with zero extra wrapper models in Workspace.',
					'- ServerHost snapshots static non-Blur stage geometry into ReplicatedStorage.BlurMapSnapshot at startup for the 3D Layout Editor.',
					'- Use Extras -> Whitelist -> view users / unlock someone / lock someone to manage live operator access.',
				}, '\n'),
			},
		},
		example = {
			h = 'Worked Example: First-Time Venue Setup',
			b = table.concat({
				'1. Open Workspace.Blur.Stages.Main.Config.Settings in Roblox Studio.',
				'2. Set public = false, add your UserId or Group Rank to whitelist, and enable autosave.',
				'3. Launch Play: click Enter Blur on Console_1, then open View (Extras) -> Show File -> Save Now.',
			}, '\n'),
		},
	},
	{
		id = 'rig',
		title = '2. Rig & Auto-Detect',
		where = 'Workspace.Blur.Stages.Main.Rig (main / hoist / pyro / fireworks)',
		summary = 'Numbered fixture sorting, use-folder anatomy, automatic detection, and Reducer light batching.',
		keywords = 'rig use lamps beam wash par laser display hoist pyro fireworks reducer',
		widget = 'rig',
		sections = {
			{
				h = 'Numbered Folders & Auto-Detection',
				b = table.concat({
					'Drop any fixture folder into Rig.main, Rig.hoist, Rig.pyro, or Rig.fireworks with numbered models (1, 2, 3...) and Blur detects it from its "use" folder automatically:',
					'- use/lamps/beam or use/lamps/gobo -> Profile / Spot (pan, tilt, iris, zoom, gobo)',
					'- use/lamp + pan/tilt motors -> Moving Wash (no motors -> Static Par)',
					'- use/pixels with Beams -> Laser (with Lights -> Pixel Matrix / LED Bar)',
					'- use/screen or use/display -> LED Display (works with GIF Player)',
				}, '\n'),
			},
			{
				h = 'Reducer (Light Batching)',
				b = 'ConsoleApp.Modules.Reducer automatically consolidates every pixel group inside use/pixels that contains SpotLights (2+) into one follower SpotLight, keeping huge stages smooth regardless of fixture names. Enabled by default; toggle ON/OFF anytime from About -> Reducer.',
			},
		},
		example = {
			h = 'Worked Example: Adding 8 Custom Moving Spots',
			b = table.concat({
				'1. Create Workspace.Blur.Stages.Main.Rig.main.MySpot and place 8 models named "1" through "8" left-to-right.',
				'2. Include use/lamps/beam and pan/tilt joints inside each model.',
				'3. Press Play and open Select Fixtures: MySpot appears automatically in the picker.',
			}, '\n'),
		},
	},
	{
		id = 'canvas',
		title = '3. Canvas, Tabs & Pages',
		where = 'Top Bar -> Tabs / Pages (1..5) / View (Canvas & Extras)',
		summary = 'Build custom 16x8 console layouts across tabs, 5 pages, Viewport modes, and Themes.',
		keywords = 'canvas grid window tab page viewport extend duplicate theme gradient wallpaper',
		widget = 'canvas',
		sections = {
			{
				h = '16x8 Grid & Window Management',
				b = table.concat({
					'- Every Page is a 16-column by 8-row grid. Right-click and drag across empty cells to draw any Pool, Fader, Playback, Timecode, or Hoist window.',
					'- Right-click any window header cell (top-left) for Pool Properties: Rename, Recolor, Move/Resize, Duplicate, or Delete Window.',
				}, '\n'),
			},
			{
				h = 'Tabs, Pages, Viewport Modes & Themes',
				b = table.concat({
					'- Each Tab stores up to 5 Pages (e.g. Page 1 Main, Page 2 FX & Steps, Page 3 Color & Spectrum).',
					'- View (Extras) -> Viewport switches Extend (independent pages per screen), Duplicate, Primary, or Secondary.',
					'- View (Extras) -> Other -> Themes customizes Console Wallpapers, Animated GIF Backgrounds, and Canvas Gradients.',
				}, '\n'),
			},
		},
		example = {
			h = 'Worked Example: 2-Screen Operator Layout',
			b = table.concat({
				'1. Draw Groups (8x4) and Playback/Fader windows on Page 1 of Console_1.',
				'2. Draw Effects and Color windows on Page 2, then open Viewport -> Extend so Console_2 opens Page 2 live!',
			}, '\n'),
		},
	},
	{
		id = 'select',
		title = '4. Selecting & 3D Layout Editor',
		where = 'Top Bar -> Select | Clear Selections',
		summary = 'Pick fixtures with Select Fixtures, paint custom chase order in 3D Layout Editor, and layer multiple fixture types.',
		keywords = 'select fixtures layout editor paint erase order wasd orbit blurmapsnapshot mix',
		widget = 'select',
		sections = {
			{
				h = 'Select Everything vs 3D Layout Editor',
				b = table.concat({
					'1. Click Select Fixtures on the top bar -> pick a fixture model (e.g. profile) -> pick a module (e.g. main).',
					'2. Choose "select everything" for all units in model order, or "launch editor" to open the 3D Layout Editor.',
					'3. In Layout Editor, right-drag to orbit, fly around ReplicatedStorage.BlurMapSnapshot with WASD + Q/E, and tune Cam Speed.',
					'4. Click or drag across the grey fixture circles to paint order (1, 2, 3...). Picked circles turn pure white! Use Erase, Select All, or Clear anytime.',
				}, '\n'),
			},
			{
				h = 'Mixing Multiple Fixtures in One Selection',
				b = 'When at least 1 fixture is already selected, Select Fixtures automatically adds "add everything" and "add via editor". Use them to layer Profiles + Washes + Pars together before dialing Encoders or saving a Group!',
			},
		},
		example = {
			h = 'Worked Example: Center-Out Paint Order on Truss',
			b = table.concat({
				'1. Open Select Fixtures -> profile -> main -> Launch Editor.',
				'2. Click middle profiles #4 and #5 first (numbers 1, 2), then work outward to #1 and #8.',
				'3. Click the green checkmark, then launch an Effect (Phase 0..360): the wave sweeps from center out!',
			}, '\n'),
		},
	},
	{
		id = 'groups',
		title = '5. Saving & Combining Groups',
		where = 'Groups Window (+ / Click / Shift+Click / Right-Click)',
		summary = 'Save reusable selections, combine multiple Groups together with Shift/Ctrl, and edit groups side-by-side.',
		keywords = 'group groups combine merge shift ctrl edit overwrite pool selection',
		widget = 'groups',
		sections = {
			{
				h = 'Saving & Editing Groups',
				b = table.concat({
					'- Select your fixtures, then click any empty "+" tile inside a Groups window. Toggle checkmarks per selection block, name it, and save.',
					'- Right-click any existing Group tile -> Edit to inspect New Selections vs Selections to Overwrite side-by-side.',
					'- Groups scope Effects & Steps strictly to that Group\'s fixtures rather than touching every model of that type.',
				}, '\n'),
			},
			{
				h = 'Combining Multiple Groups Together',
				b = table.concat({
					'- Left-click a Group tile normally to replace your current active selection.',
					'- Hold Shift (or Ctrl) while left-clicking another Group tile to MERGE its fixtures into your active selection!',
					'- After Shift-clicking 2 or 3 Groups together, click an empty "+" Group tile to save the combined Master Group permanently.',
				}, '\n'),
			},
		},
		example = {
			h = 'Worked Example: Merging Left + Right + Front Wash',
			b = table.concat({
				'1. Save "Spots L" and "Spots R" in your Groups window.',
				'2. Click "Spots L", hold Shift and click "Spots R", then use Select Fixtures -> par -> Add Everything.',
				'3. Click "+" in Groups and save as "Full Front+Spot" for synchronized chorus effects.',
			}, '\n'),
		},
	},
	{
		id = 'encoders',
		title = '6. Encoders & Attributes',
		where = 'Top Bar -> Encoders (Attributes Tab)',
		summary = 'Dial wheels, 4 attribute pages, Locate, Follow tracking, Default/High/Low, and safe click-blocking.',
		keywords = 'encoders attributes wheels dim shutter pan tilt zoom iris gobo spin locate follow',
		widget = 'encoders',
		sections = {
			{
				h = 'Attribute Categories',
				b = table.concat({
					'- Intensity: dim, shutter, hue, saturation, red, green, blue.',
					'- Optic: iris, gobo, gobo spin, wheel, zoom, length, width, pitch.',
					'- Position & Dynamic: spin, pan, tilt, height, spin speed, pan speed, tilt speed.',
				}, '\n'),
			},
			{
				h = 'Locate, Follow & Click-Blocking',
				b = 'Press Locate to snap selected fixtures to 100% white home beam. Use Follow windows to aim moving heads dynamically at players or stage parts. Encoders block background clicks so pools behind them never trigger by accident.',
			},
		},
		example = {
			h = 'Worked Example: Crowd Aim & Position Preset',
			b = table.concat({
				'1. Click your "Overhead Profiles" Group and open Encoders -> Locate.',
				'2. Dial Position -> Tilt down toward crowd and Optic -> Zoom narrow, then click "+" in a Position window with 1.2s fade.',
			}, '\n'),
		},
	},
	{
		id = 'tricks',
		title = '7. Tricks Tab (Phase & Symmetry)',
		where = 'Top Bar -> Encoders -> Tricks Tab',
		summary = 'Symmetrical fanning and fixture subdivision with Highlight, Groups, Blocks, Wings, Align, and Shuffle.',
		keywords = 'tricks highlight groups blocks wings align shuffle circular reset negative fan',
		widget = 'tricks',
		sections = {
			{
				h = 'Groups, Blocks, Wings & Align',
				b = table.concat({
					'- Groups (N): Repeats the phase pattern every N fixtures.',
					'- Blocks (N): Combines N adjacent fixtures into one synced block step.',
					'- Wings (N): Splits units into N mirrored groups flipping traversal direction. Negative Wings (-N) also invert the waveform.',
					'- Align (<, >, ><, <>, -><, -<>): Fans encoder adjustments monotonically or symmetrically without altering stored presets.',
				}, '\n'),
			},
			{
				h = 'Highlight, Shuffle & Circular',
				b = 'Highlight isolates active units in clean white for aiming. Shuffle randomizes fixture order and Circular rotates indices smoothly.',
			},
		},
		example = {
			h = 'Worked Example: Symmetrical Inward X-Fan',
			b = table.concat({
				'1. Select 8 Washes, open Encoders -> Tricks, set Wings = 2 and Align = <>.',
				'2. Switch to Attributes -> Pan and dial +25: left 4 and right 4 mirror cleanly toward center!',
			}, '\n'),
		},
	},
	{
		id = 'color_spectrum',
		title = '8. Color Pool & 8-Slot Pie',
		where = 'Color Window (+ / Right-Click -> Edit) & Spectrum Window',
		summary = 'Unified 8-slot color designer, multi-color pie circles, 5 distribution modes, and Spectrum HSV wheel.',
		keywords = 'color pool pie circle 8 slots align pair odd even blocks spectrum wheel pixel',
		widget = 'color_spectrum',
		sections = {
			{
				h = 'Unified 8-Slot Pie Designer (+ & Edit)',
				b = table.concat({
					'- Click any slots 1..8 to assign colors (updates live in-place; right-click any slot to clear).',
					'- Selected slots are always ordered lowest to highest index and rendered as clean N-slice pie circles in the pool.',
					'- Distribution Modes: Align (multi-stop gradient lerp), Pair, Odd, Even, or Blocks.',
				}, '\n'),
			},
			{
				h = 'Spectrum Window',
				b = 'Drag the live HSV Spectrum wheel with All, Odd, Even, Left, Right, or Pixel alignment strips for instant live recoloring.',
			},
		},
		example = {
			h = 'Worked Example: Tri-Color EDM Split Look',
			b = table.concat({
				'1. In a Color window click "+", set Cyan in Slot 1, White in Slot 3, Magenta in Slot 7.',
				'2. Click "blocks" at the bottom and press the green checkmark: click the new 3-slice pie tile with LED Bars selected!',
			}, '\n'),
		},
	},
	{
		id = 'effects',
		title = '9. Effects, Waveforms & Presets',
		where = 'Effects Window (+ -> Custom / Standard Presets)',
		summary = 'Group-scoped looping waveforms (16 shapes), BPM linking, Phase, Wings/Blocks, Scale, and Trigger Modes.',
		keywords = 'effects waveform sine pwm bump ramp random phase bpm width direction bounce scale fade',
		widget = 'effects',
		sections = {
			{
				h = '16 Built-In Waveforms & Parameters',
				b = table.concat({
					'- Effects strictly target your active selection or assigned Group (multi-layer per slot supported).',
					'- 16 Waveforms: random, pwm, flat-, flat+, sine, cosine, wavy sine, wavy cosine, ramp+, ramp-, ramp, phase 1/2/3, bump, and swing.',
					'- Tune Width (0..100%), Direction (1/-1), Bounce, Scale (Absolute vs Relative), Phase From/To (0..360), Fade, and Single Shot.',
				}, '\n'),
			},
			{
				h = 'BPM Links, Trigger Modes & Presets',
				b = 'Bind BPM straight to a live Fader or Tap BPM slot. Right-click any Effect tile to choose Toggle, Hold, Flash, On/Off, or Fade duration. Or browse ready-made patterns via + -> Presets.',
			},
		},
		example = {
			h = 'Worked Example: Center-Out Dimmer Fly Wave',
			b = table.concat({
				'1. Select your Profiles Group -> Effects "+" -> Custom Effect.',
				'2. Attribute = dim, Form = sine, Width = 40, Phase = 0..360, Wings = 2, BPM = 128, Scale = Relative.',
				'3. Click Play to preview live, then click Accept and name it "Chorus Wave".',
			}, '\n'),
		},
	},
	{
		id = 'steps',
		title = '10. Steps (Timed ADSR Macros)',
		where = 'Steps Window (+)',
		summary = 'Timed multi-attribute macro sequences with Wait, Attack, Dwell, Decay envelopes, and clean Revert.',
		keywords = 'steps macros adsr attack dwell decay wait revert single shot cue hit',
		widget = 'steps',
		sections = {
			{
				h = 'How Step Differs From Effect',
				b = table.concat({
					'- Effects loop continuously; Steps are timed one-shot cue sequences (great for drops, blinders, and blackouts).',
					'- Steps write onto a temporary channel and cleanly revert to base values when finished if Revert is enabled.',
				}, '\n'),
			},
			{
				h = 'Timeline Entries & ADSR Envelopes',
				b = 'Each entry defines Group, Attribute, From -> To range, Wait delay after the prior entry, and Attack -> Dwell -> Decay timings scaled by Master BPM. Enable Single Shot for instant hits.',
			},
		},
		example = {
			h = 'Worked Example: Strobe/Blinder Impact Hit',
			b = table.concat({
				'1. Select Blinders -> Steps "+" -> Entry 1: Attribute = dim (0 -> 100).',
				'2. Set Attack = 0.04s, Dwell = 0.25s, Decay = 0.55s, Revert = ON, Single Shot = ON.',
				'3. Map to Spacebar via Right-Click -> Keybind: each hit flashes and decays smoothly to base!',
			}, '\n'),
		},
	},
	{
		id = 'gobos',
		title = '11. Gobos, Decals, Zoom & Iris',
		where = 'Gobo Pool (+ / Custom Draw) & Encoders -> Optic',
		summary = 'Beam-ring patterns, Decal & Custom-Drawn gobos, Zoom spread vs Iris radius, Spin, and Individual Raycast.',
		keywords = 'gobos decal draw zoom iris gobo spin raycast open tri quad octo spot',
		widget = 'gobos',
		sections = {
			{
				h = 'Geometric Rings vs Decal & Custom Draw',
				b = table.concat({
					'- Slots 0..15 project structured multi-beam geometric rings (Open, Tri, Quad, Octo, Star, Cluster, Crown) with Gobo Spin.',
					'- Built-in Decal Gobos + the "+" Custom Shape Drawer let you project uploaded Roblox decals or freehand shapes.',
				}, '\n'),
			},
			{
				h = 'Zoom vs Iris & Individual Raycast Toggle',
				b = table.concat({
					'- Zoom expands or narrows overall beam cone spread; Iris scales individual spot aperture radius (5..100%).',
					'- Individual Raycast (About -> Individual Raycast: OFF/ON) defaults OFF so 100+ fixtures stay smooth while keeping players excluded from decals.',
				}, '\n'),
			},
		},
		example = {
			h = 'Worked Example: Rotating Star Tunnel',
			b = table.concat({
				'1. Select Profiles -> Gobo Pool "+" -> pick Octo (or draw a Star with "+").',
				'2. In Encoders -> Optic, set Gobo Spin = 35, Zoom = 80, and lower Iris to 25% for crisp aerial beams.',
			}, '\n'),
		},
	},
	{
		id = 'textures',
		title = '12. Beam Textures & Custom Beams',
		where = 'Texture Pool (+ -> Pick or Create Custom Beam)',
		summary = 'Apply Wrap, Stretch, or Static beam textures across Profiles, Washes, and Lasers, or author custom beams.',
		keywords = 'textures beam texture wrap stretch static speed brightness lightemission width',
		widget = 'textures',
		sections = {
			{
				h = 'Applying & Resetting Textures',
				b = 'Select fixtures with beams and click any Texture slot to apply scrolling volumetric beam streaks. Pick the default beam slot anytime to restore clean beams.',
			},
			{
				h = 'Custom Beam Builder Fields',
				b = 'Click "+" -> "+" Create Custom Beam to configure Name*, Texture ID*, Mode (Wrap / Stretch / Static), Texture Speed, Brightness, Transparency (0..1), Width, LightEmission, LightInfluence, and FaceCamera.',
			},
		},
		example = {
			h = 'Worked Example: Fast Plasma Streak Beam',
			b = table.concat({
				'1. Open Texture "+" -> Create Custom Beam -> enter your vertical streak decal ID.',
				'2. Set Mode = Wrap, Texture Speed = 3.0, Brightness = 6, LightEmission = 1, then apply to Profiles + Lasers!',
			}, '\n'),
		},
	},
	{
		id = 'lasers',
		title = '13. Lasers (150 Presets & Frames)',
		where = 'Effects (+) with Lasers Selected | Extras -> Other -> Lasers',
		summary = '150 Blur Laser presets across 12 categories, Frame-by-Frame editor with auto-interpolation, and per-unit controls.',
		keywords = 'lasers 150 presets frame by frame interpolation beams blackout length color',
		widget = 'lasers',
		sections = {
			{
				h = '150 Presets & Frame-by-Frame Editor',
				b = table.concat({
					'- With Lasers selected, Effects "+" offers "Presets" (150 curated shows in Chunk_1..Chunk_4) and "Frame by Frame".',
					'- LaserPresetCatalog.sampleFrameSlot maps 15-beam patterns smoothly onto 12-beam models.',
					'- In Frame-by-Frame, toggle individual beams, drag Pan/Tilt endpoints, set FPS/Loop, and auto-fill smooth missing frames!',
				}, '\n'),
			},
			{
				h = 'Per-Unit Controls (Other -> Lasers)',
				b = 'Open View (Extras) -> Other -> Lasers to switch active unit index, dial Beam Length, toggle beams 1..16 per unit, trigger Blackout, or enable Spot Wash lighting.',
			},
		},
		example = {
			h = 'Worked Example: Smooth Custom Pan/Tilt Laser Fan',
			b = table.concat({
				'1. Select your Laser Group -> Effects "+" -> Frame by Frame.',
				'2. Author Frame 1 (low angle) and Frame 2 (high angle), click Auto-Interpolate, set FPS = 18 & Loop = ON.',
				'3. Trigger any Color tile to tint the animated laser sweep under master Dimmer!',
			}, '\n'),
		},
	},
	{
		id = 'gifs',
		title = '14. Displays & Creating GIFs',
		where = 'GIF Pool (+ -> Pick or Create Custom GIF) & Display Groups',
		summary = 'Build animated LED spritesheet GIFs, configure FPR/Frames/Rows/Pixel dimensions, and run multi-group displays.',
		keywords = 'gif gifs display led screen spritesheet fps fpr frames rows width height target group',
		widget = 'gifs',
		sections = {
			{
				h = 'Spritesheet Parameters & Pixel Slicing',
				b = table.concat({
					'- Blur slices grid spritesheets uploaded to Roblox: enter Name* and Image ID*, plus FPS (playback speed).',
					'- Set FPR (Frames Per Row = columns across), Total Frames, and Rows (leave Auto for ceil(frames/fpr)).',
					'- Optional: set exact Image Width (px) & Image Height (px) if your spritesheet uses custom padding or resolution.',
				}, '\n'),
			},
			{
				h = 'Display Groups & Concurrent Playback',
				b = 'Select Displays first or right-click any saved GIF slot -> Display Target Group to lock playback to specific screens (e.g. "DJ Screen" vs "Side Walls"). Multiple Display Groups play different GIFs simultaneously.',
			},
		},
		example = {
			h = 'Worked Example: Turning a 4x4 Sheet into a Stage GIF',
			b = table.concat({
				'1. Upload a 4-column x 4-row (16-frame) spritesheet image to Roblox and copy the numeric Asset ID.',
				'2. Click "+" in your GIF window -> "+" Create Custom GIF: Name = "GridWave", Image ID, FPS = 20, FPR = 4, Frames = 16.',
				'3. Right-click -> Display Target Group -> pick "Main Screen", then click to animate!',
			}, '\n'),
		},
	},
	{
		id = 'hoists',
		title = '15. Hoists & Tilting Truss Physics',
		where = 'Rig.hoist | Hoist Window | Encoders -> Position -> Height',
		summary = 'Asymmetrical 2+ hoist truss tilting physics, max-drop limits, hoist groups, and motorized sweeps.',
		keywords = 'hoist hoists truss physics tilt drop height motor rig',
		widget = 'stage_fx',
		sections = {
			{
				h = 'Physical 2-Hoist Truss Tilting',
				b = 'Lowering Left Hoist while Right Hoist stays raised tilts the rigged truss realistically between motor endpoints without detaching welds or locking up.',
			},
			{
				h = 'Hoist Groups, Max Drop & Automation',
				b = 'Manage all hoists from a Hoist window, save Hoist Groups, dial Height cleanly from Encoders -> Position, save angled Position presets with smooth Fade times, or run slow Wave Effects across trusses.',
			},
		},
		example = {
			h = 'Worked Example: Angled Center Truss Tilt',
			b = table.concat({
				'1. Select Hoist #1 (left) and lower Height to -10 in Encoders; leave Hoist #2 at 0.',
				'2. Save as Position preset "Tilt Left" (Fade = 2.5s), then save both at 0 as "Level Trim".',
			}, '\n'),
		},
	},
	{
		id = 'pyro',
		title = '16. Pyrotechnics & Fireworks',
		where = 'Pyro Window (+) & Firework Window (+)',
		summary = 'Trigger Sparkulars, Flames, CO2, Haze, Confetti, and custom-drawn Fireworks via On/Off, Hold, Pulse, or Random.',
		keywords = 'pyro fireworks sparks flame co2 confetti shell draw crackle hold pulse rand kill',
		widget = 'stage_fx',
		sections = {
			{
				h = 'Pyro Categories & Firing Modes',
				b = table.concat({
					'- Supports both flat Rig.pyro/<unit> and typed Rig.pyro/<type>/<unit>/use/particle (Cold Sparks, Flames, CO2, Fog/Haze, Confetti).',
					'- Modes per slot: ON/OFF (toggle latch), HOLD (dead-man switch while held), PULSE (timed duration burst), or RAND (staggered ripple) + Height & Color Tint.',
				}, '\n'),
			},
			{
				h = 'Firework Presets & Custom 2D Draw Shells',
				b = 'Pick built-in shells (Gold Willow, Peony, Chrysanthemum, Saturn Ring) OR launch Custom Shape Draw to sketch stars/hearts/spirals with custom Altitude, Speed, Stars, Gravity, Life, Two-Tone Color, Rainbow, and Crackle.',
			},
		},
		example = {
			h = 'Worked Example: Keybound CO2 Hold + Heart Shell',
			b = table.concat({
				'1. Select CO2 jets -> Pyro "+" -> Cryo Geyser -> Mode = HOLD, Height = 1.4 -> Keybind to "G".',
				'2. Firework "+" -> Custom Draw -> tap Heart stamp, enable Crackle, Altitude = 95, Stars = 64 -> click Test Launch.',
			}, '\n'),
		},
	},
	{
		id = 'faders',
		title = '17. Faders, Playbacks & Showfiles',
		where = 'Fader / Playback / Timecode | Top Bar Record | Extras',
		summary = 'Reactive Read links (.../Window/Slot), Master faders, Playback cue stacks, ARM/REC Timecode, Keybinds, Clock & Save History.',
		keywords = 'faders playback timecode record clock keybinds save autosave history undo oops language',
		widget = 'faders',
		sections = {
			{
				h = 'Reactive Paths, Master Modes & Clock',
				b = table.concat({
					'- Bind any numeric parameter (BPM, Speed, Fade, Range, Wait) to a live Fader, BPM, or Clock slot using ".../WindowName/SlotName" via the Search button.',
					'- Set Master Mode to Grand, BPM, Rate, or Size master. Drag the Clock slider and release to apply time of day.',
					'- Use Playback windows for ordered Go / Back / Pause cue stacks with smooth Fade times.',
				}, '\n'),
			},
			{
				h = 'Keybinds, ARM -> REC, Save History, Oops & Languages',
				b = table.concat({
					'- Right-click any slot to assign keys inside Keybind Palettes. Click Record (ARM -> REC) to capture live cues straight onto a Timecode track.',
					'- Extras -> Show File handles Save Now, Autosave, and 10 DataStore History snapshots; Oops gives 15-level client Undo; Language translates all UI & Docs per user across 11 languages.',
				}, '\n'),
			},
		},
		example = {
			h = 'Worked Example: Binding Live BPM Fader to Effects',
			b = table.concat({
				'1. Create a Fader named "Tempo" with From = 60, To = 180.',
				'2. Open your Effect -> tap BPM -> click the Search (magnifier) icon and choose your Tempo fader slot.',
				'3. Slide Tempo smoothly from 90 to 145 BPM live during playback!',
			}, '\n'),
		},
	},
	{
		id = 'migration',
		title = '18. Legacy Kit Importer & GPL-3.0',
		where = 'Extras -> About -> Import Legacy Kit',
		summary = 'On-demand legacy kit migration into 3-page fixture tabs, contributor handover guide, and GNU GPL-3.0 license.',
		keywords = 'legacy importer migration legacy 3 pages tabs credits gpl-3.0 open source handover',
		widget = 'migration',
		sections = {
			{
				h = 'Zero-Coupling Legacy Kit Importer',
				b = table.concat({
					'- Blur loads with zero Legacy dependency until you click "Import Legacy Kit" inside About.',
					'- Scans legacy Legacy data cleanly to generate 1 Tab per fixture with 3 Pages (Page 1: Main, Page 2: FX & Macros, Page 3: Color & Spectrum) plus preserved keybinds.',
				}, '\n'),
			},
			{
				h = 'Open-Source Handover (GNU GPL-3.0)',
				b = 'Blur v1 is unobfuscated and released free under GNU GPL-3.0. Every "?" button across all editors opens straight to its matching topic and worked example here.',
			},
		},
		example = {
			h = 'Worked Example: Migrating an Existing Legacy Show',
			b = table.concat({
				'1. Keep your old Legacy kit in Workspace beside Blur and press Play.',
				'2. Open View (Extras) -> About -> Import Legacy Kit -> verify your generated 3-page tabs.',
				'3. Move fixtures into Blur Rig, save your Showfile in Extras -> Show File, then delete the legacy Legacy model.',
			}, '\n'),
		},
	},
	{
		id = 'cascade3d',
		title = '19. 3D Cascading',
		where = 'Effect Pool -> + -> 3D Cascading',
		summary = '3D spatial ripple waves from movable/rotatable point emitters with shapes, gradients, open blocks, and faders.',
		keywords = '3d cascading ripple emitter gizmo move rotate sphere box plane cross diamond cylinder pixel main gradient open block fader',
		widget = 'effects',
		sections = {
			{
				h = '3D Viewport & Transform Gizmos',
				b = table.concat({
					'- Open any Effect Pool -> + -> 3D Cascading (or right-click -> Edit on an existing 3D Cascade).',
					'- Use Select (Shift+click for multi-select), Move (X/Y/Z arrows), and Rotate (X/Y/Z rings) directly over your stage.',
					'- Right-drag to orbit, scroll to zoom, WASD + Q/E to fly, and toggle Stage Live to preview on the real rig.',
				}, '\n'),
			},
			{
				h = 'Shapes, Main vs Pixel, Color Ramp & Faders',
				b = table.concat({
					'- 6 shapes (Sphere, Box, Plane, Cross, Diamond, Cylinder) and 6 animated motion paths.',
					'- Toggle Main (per-fixture origin) vs Pixel (per-cell 3D coordinate) and Gradient vs Open Block (pure hard-split colors with zero blending).',
					'- Bind any fader to Manual Wave Push (Progress), Mix, Speed, or Radius.',
				}, '\n'),
			},
		},
		example = {
			h = 'Worked Example: Manual Fader Wave Push',
			b = table.concat({
				'1. Create a 3D Cascading effect and move the emitter to stage center.',
				'2. Open Target & Faders -> bind Progress to a fader and click Accept.',
				'3. Trigger the effect and scrub the fader 0-100% to push the 3D wave live.',
			}, '\n'),
		},
	},
	{
		id = 'nodegraph',
		title = '20. Visuals & Node Graph',
		where = 'Visuals Pool -> + -> Visual Presets / Node Graph',
		summary = 'Procedural visual presets, 7-family node graph, live preview, and multi-angle display projection.',
		keywords = 'visuals node graph top chop sop pop dat mat comp shader fft 3d projection stageunfold spatialslice crisp',
		widget = 'gifs',
		sections = {
			{
				h = 'Presets & Node Graph',
				b = table.concat({
					'- Click + in any Visuals (GIF) window to choose Presets, Visual Presets, or Node Graph.',
					'- Drag headers to move nodes, hold middle-mouse to pan, and wire green OUT -> blue IN.',
					'- Toggle live preview in the corner and drag any slider for instant updates.',
				}, '\n'),
			},
			{
				h = 'Multi-Angle Display Projection',
				b = 'Supports stageUnfold, spatialSlice, cylindrical, perWall, and fitEach across any number of displays at any angle, plus selectable resolution (96..384) and Smooth/Crisp resampling.',
			},
		},
		example = {
			h = 'Worked Example: Audio-Reactive Visual Wall',
			b = table.concat({
				'1. Click + in a Visuals pool -> Visual Presets -> FFT Spectrum Wall.',
				'2. Play a song in the Songs pool and watch your LED displays react live.',
			}, '\n'),
		},
	},
	{
		id = 'audio',
		title = '21. Audio, Speakers & EQ',
		where = 'Songs / Audio / Filter Pools & Rig.main.speakers',
		summary = 'Song pool, real-time EQ faders, speaker grouping, node filter chains, and sound-to-light bands.',
		keywords = 'audio songs speakers eq mixer filter reverb compressor chorus sound to light sub mid peak',
		widget = 'faders',
		sections = {
			{
				h = 'Songs, Speakers & Real-Time EQ',
				b = table.concat({
					'- Place numbered speakers (1, 2, 3...) inside Rig.main.speakers and group them freely in Select Fixtures.',
					'- Add Roblox Audio IDs in Songs and drag live EQ/volume faders in Audio with zero modal prompts.',
				}, '\n'),
			},
			{
				h = 'Filter Chains & Sound-to-Light',
				b = 'Build 12-effect audio DSP chains in Filter. In any lighting Effect, bind range or BPM to audio/sub, audio/mid, or audio/peak.',
			},
		},
		example = {
			h = 'Worked Example: Kick-Reactive Lights',
			b = table.concat({
				'1. Start a track in Songs.',
				'2. Create a Dimmer effect and pick the audio/sub band on rangeTo.',
			}, '\n'),
		},
	},
	{
		id = 'drones',
		title = '22. Drones',
		where = 'Drones Pool & Rig.drones (1, 2, 3...)',
		summary = 'Numbered drone swarms with 3D formations, fixture grouping, color linking, and flight controls.',
		keywords = 'drones swarm formation launch hold morph rth bulkmoveto sweep',
		widget = 'rig',
		sections = {
			{
				h = 'Numbered Drone Rig & Groups',
				b = 'Place plain numbered parts or models (1, 2, 3...) inside Rig.drones. Group drones in Select Fixtures to run independent formations per group.',
			},
			{
				h = 'Flight Lifecycle',
				b = 'Use Launch, Hold, Morph, and Smart RTH Land, and link drone LEDs directly to live Sweep L/H colors.',
			},
		},
		example = {
			h = 'Worked Example: Formation Morph',
			b = table.concat({
				'1. Open a Drones window and click Launch.',
				'2. Switch formations to smoothly morph the swarm in 3D.',
			}, '\n'),
		},
	},
	{
		id = 'cams',
		title = '23. Broadcast Cams',
		where = 'Cams Window',
		summary = '2D/3D Cam Window, Watch Cam bar, 3D fly-cam, Player View Sync, Bezier paths, and Letterbox.',
		keywords = 'cams camera watch esc fly sync player view bezier letterbox fov fade',
		widget = 'select',
		sections = {
			{
				h = '2D / 3D Setup & Player View Sync',
				b = 'Switch between 2D and 3D views in the Cams window. Fly with WASD or enable Sync Player View to capture your current camera angle into a cue.',
			},
			{
				h = 'Live Broadcast Controls',
				b = 'Click Watch Cam to go live (press Esc to exit). Configure Black/White fades, Cinematic Letterbox, Auto-FOV, and multi-point Bezier camera paths.',
			},
		},
		example = {
			h = 'Worked Example: Cinematic Stage Sweep',
			b = table.concat({
				'1. Save two camera positions in the Cams window.',
				'2. Create a Bezier path cue between them and click Watch Cam.',
			}, '\n'),
		},
	},
	{
		id = 'macros',
		title = '24. Macros & Crowd',
		where = 'Macros & Crowd Windows',
		summary = 'Node-based rig macros and synced crowd glowsticks with spatial sweeps and fixture color linking.',
		keywords = 'macros nodes automation crowd glowsticks wristbands sweep width color link',
		widget = 'steps',
		sections = {
			{
				h = 'Node Macros',
				b = 'Click + in a Macros window to chain Select Group, Set Attribute, Set Color, Wait, Toggle Effect, Pyro/Firework, Audio, and Blackout into one-click cues.',
			},
			{
				h = 'Synced Crowd Glowsticks',
				b = 'Run directional sweeps (top-down, left-right, diagonal corners), adjust the built-in width fader for crowd size, and link wristband color live to any fixture.',
			},
		},
		example = {
			h = 'Worked Example: One-Click Drop Macro',
			b = table.concat({
				'1. Wire Select Group -> Set Color -> Toggle Effect -> Pyro in Macros.',
				'2. Right-click the macro tile -> Keybind to trigger on the drop.',
			}, '\n'),
		},
	},
	{
		id = 'management',
		title = '25. Management & Security',
		where = 'Extras -> Management & Rig.security',
		summary = 'Operator roles, restricted pools, tags/gamepasses, Rig.security barriers, Show Mode Lock, and commands.',
		keywords = 'management security roles whitelist vip gamepass barrier invisible wall show mode lock commands f2',
		widget = 'overview',
		sections = {
			{
				h = 'Roles, Tags & Rig.security Barriers',
				b = 'Manage operators, role-based pool permissions, Gamepass/custom tags, and invisible VIP barriers inside Rig.security from Extras -> Management.',
			},
			{
				h = 'Show Mode Lock & Quick Commands',
				b = 'Lock window layout during live shows via Show Mode Lock, and press F2 or ~ to open Quick Search and built-in show commands.',
			},
		},
		example = {
			h = 'Worked Example: VIP Room Access Wall',
			b = table.concat({
				'1. Place an invisible wall part inside Rig.security.',
				'2. Assign a VIP role or Gamepass ID in Extras -> Management so only VIPs pass through.',
			}, '\n'),
		},
	},
}

local function buildWidget(parent, kind, common, trackConn, tr)
	tr = tr or function(s) return s end
	local box = Instance.new('Frame')
	box.LayoutOrder = 99
	box.Size = UDim2.new(1, 0, 0, 148)
	box.BackgroundColor3 = common.color.tile
	box.BorderSizePixel = 0
	box.ClipsDescendants = true
	box.ZIndex = 8
	box.Parent = parent
	makeCorner(box, 10)
	makeStroke(box, common.color.stroke, 1.5, 0.2)

	local hdr = Instance.new('TextLabel')
	hdr.Position = UDim2.fromOffset(12, 8)
	hdr.Size = UDim2.new(1, -24, 0, 18)
	hdr.BackgroundTransparency = 1
	hdr.FontFace = common.font.bold
	hdr.Text = string.upper(tr('interactive preview'))
	hdr.TextColor3 = common.color.textDim
	hdr.TextSize = 11
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.ZIndex = 9
	hdr.Parent = box

	local stage = Instance.new('Frame')
	stage.Position = UDim2.fromOffset(12, 30)
	stage.Size = UDim2.new(1, -24, 1, -40)
	stage.BackgroundColor3 = common.color.bar
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.ZIndex = 9
	stage.Parent = box
	makeCorner(stage, 8)
	makeStroke(stage, common.color.strokeDim, 1, 0.35)

	local function makeMiniBtn(p, txt, pos, size)
		local b = Instance.new('TextButton')
		b.Position = pos
		b.Size = size
		b.BackgroundColor3 = common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = txt
		b.TextColor3 = common.color.textSoft
		b.TextSize = 11
		b.BorderSizePixel = 0
		b.ZIndex = 10
		b.Parent = p
		makeCorner(b, 6)
		local st = makeStroke(b, common.color.stroke, 1, 0.3)
		return b, st
	end

	if kind == 'canvas' then

		local cols, rows = 8, 3
		local cellW, cellH = 38, 26
		local gridOriginX, gridOriginY = 12, 10
		local targetCol, targetRow = 0, 0

		for r = 0, rows - 1 do
			for c = 0, cols - 1 do
				local cell = Instance.new('TextButton')
				cell.Position = UDim2.fromOffset(gridOriginX + c * (cellW + 4), gridOriginY + r * (cellH + 4))
				cell.Size = UDim2.fromOffset(cellW, cellH)
				cell.BackgroundColor3 = common.color.tile
				cell.BackgroundTransparency = 0.4
				cell.Text = ''
				cell.AutoButtonColor = false
				cell.BorderSizePixel = 0
				cell.ZIndex = 10
				cell.Parent = stage
				makeCorner(cell, 4)
				cell.MouseButton1Click:Connect(function()
					targetCol = math.clamp(c, 0, cols - 3)
					targetRow = math.clamp(r, 0, rows - 2)
				end)
			end
		end

		local win = Instance.new('Frame')
		win.Size = UDim2.fromOffset(cellW * 3 + 8, cellH * 2 + 4)
		win.Position = UDim2.fromOffset(gridOriginX, gridOriginY)
		win.BackgroundColor3 = Color3.fromRGB(36, 36, 42)
		win.BorderSizePixel = 0
		win.ZIndex = 12
		win.Parent = stage
		makeCorner(win, 6)
		makeStroke(win, common.color.white, 1.5, 0.1)

		local wLbl = Instance.new('TextLabel')
		wLbl.Size = UDim2.fromScale(1, 1)
		wLbl.BackgroundTransparency = 1
		wLbl.FontFace = common.font.bold
		wLbl.Text = tr('effects') .. '\n(' .. tr('click grid!') .. ')'
		wLbl.TextColor3 = common.color.white
		wLbl.TextSize = 11
		wLbl.ZIndex = 13
		wLbl.Parent = win

		local info = Instance.new('TextLabel')
		info.Position = UDim2.fromOffset(360, 14)
		info.Size = UDim2.new(1, -372, 1, -28)
		info.BackgroundTransparency = 1
		info.FontFace = common.font.medium
		info.Text = tr('Mini 16x8 Grid\nWindow auto-slides\nacross cells.\nClick any cell\nto snap it!')
		info.TextColor3 = common.color.textDim
		info.TextSize = 12
		info.TextWrapped = true
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.ZIndex = 10
		info.Parent = stage

		local tAcc = 0
		local autoTimer = 0
		trackConn(runService.RenderStepped:Connect(function(dt)
			tAcc += dt
			autoTimer += dt
			if autoTimer >= 2.2 then
				autoTimer = 0
				targetCol = (targetCol + 2) % (cols - 2)
				targetRow = (targetRow + 1) % (rows - 1)
			end
			local tx = gridOriginX + targetCol * (cellW + 4)
			local ty = gridOriginY + targetRow * (cellH + 4)
			local cur = win.Position
			local a = math.min(1, dt * 8)
			win.Position = UDim2.fromOffset(
				cur.X.Offset + (tx - cur.X.Offset) * a,
				cur.Y.Offset + (ty - cur.Y.Offset) * a
			)
		end))

	elseif kind == 'faders' then

		local trackBtn = Instance.new('TextButton')
		trackBtn.Position = UDim2.fromOffset(22, 10)
		trackBtn.Size = UDim2.fromOffset(48, 88)
		trackBtn.BackgroundColor3 = common.color.tile
		trackBtn.Text = ''
		trackBtn.AutoButtonColor = false
		trackBtn.ZIndex = 10
		trackBtn.Parent = stage
		makeCorner(trackBtn, 8)
		makeStroke(trackBtn, common.color.white, 1.5, 0.25)

		local rail = Instance.new('Frame')
		rail.AnchorPoint = Vector2.new(0.5, 0.5)
		rail.Position = UDim2.fromScale(0.5, 0.5)
		rail.Size = UDim2.fromOffset(3, 66)
		rail.BackgroundColor3 = Color3.fromRGB(110, 110, 115)
		rail.BorderSizePixel = 0
		rail.ZIndex = 11
		rail.Parent = trackBtn

		local thumb = Instance.new('Frame')
		thumb.AnchorPoint = Vector2.new(0.5, 0.5)
		thumb.Size = UDim2.fromOffset(30, 8)
		thumb.Position = UDim2.fromScale(0.5, 0.5)
		thumb.BackgroundColor3 = common.color.white
		thumb.BorderSizePixel = 0
		thumb.ZIndex = 12
		thumb.Parent = rail
		makeCorner(thumb, 4)

		local readLbl = Instance.new('TextLabel')
		readLbl.Position = UDim2.fromOffset(88, 16)
		readLbl.Size = UDim2.new(1, -100, 0, 74)
		readLbl.BackgroundTransparency = 1
		readLbl.FontFace = common.font.monoBold
		readLbl.Text = '.../Speeds/Dim = 50'
		readLbl.TextColor3 = common.color.white
		readLbl.TextSize = 13
		readLbl.TextXAlignment = Enum.TextXAlignment.Left
		readLbl.ZIndex = 10
		readLbl.Parent = stage

		local manualPct = nil
		local tAcc = 0
		trackBtn.MouseButton1Click:Connect(function()
			manualPct = ((manualPct or 50) + 25) % 125
			if manualPct > 100 then manualPct = 0 end
		end)
		trackConn(runService.RenderStepped:Connect(function(dt)
			tAcc += dt
			local pct = manualPct or math.round((0.5 + 0.5 * math.sin(tAcc * 2.1)) * 100)
			thumb.Position = UDim2.fromScale(0.5, 1 - (pct / 100))
			local modeTxt = manualPct and tr('(Click rail to step, or watch auto-sweep)') or tr('(Auto-sweeping; click rail to step)')
			readLbl.Text = string.format('.../Speeds/%s Spd -> %d%%\n%s', tr('dim'), pct, modeTxt)
		end))

	elseif kind == 'effects' then

		local mode = 'sine'
		local bars = {}
		for i = 1, 6 do
			local bg = Instance.new('Frame')
			bg.Position = UDim2.fromOffset(18 + (i - 1) * 32, 14)
			bg.Size = UDim2.fromOffset(22, 80)
			bg.BackgroundColor3 = common.color.tile
			bg.BorderSizePixel = 0
			bg.ZIndex = 10
			bg.Parent = stage
			makeCorner(bg, 4)

			local fill = Instance.new('Frame')
			fill.AnchorPoint = Vector2.new(0, 1)
			fill.Position = UDim2.fromScale(0, 1)
			fill.Size = UDim2.fromScale(1, 0.5)
			fill.BackgroundColor3 = common.color.white
			fill.BorderSizePixel = 0
			fill.ZIndex = 11
			fill.Parent = bg
			makeCorner(fill, 4)
			bars[i] = fill
		end

		local modes = {'sine', 'pwm', 'bump', 'ramp+'}
		local modeBtns = {}
		for idx, mName in ipairs(modes) do
			local b, st = makeMiniBtn(stage, mName, UDim2.fromOffset(230 + ((idx - 1) % 2) * 84, 16 + math.floor((idx - 1) / 2) * 38), UDim2.fromOffset(76, 30))
			modeBtns[mName] = {btn = b, st = st}
			b.MouseButton1Click:Connect(function()
				mode = mName
				for k, pair in pairs(modeBtns) do
					local on = (k == mode)
					pair.btn.BackgroundColor3 = on and common.color.white or common.color.tile
					pair.btn.TextColor3 = on and common.color.black or common.color.textSoft
				end
			end)
		end
		modeBtns['sine'].btn.BackgroundColor3 = common.color.white
		modeBtns['sine'].btn.TextColor3 = common.color.black

		local tAcc = 0
		trackConn(runService.RenderStepped:Connect(function(dt)
			tAcc += dt
			for i = 1, 6 do
				local ph = (tAcc * 1.1 - (i - 1) / 6) % 1
				local v = 0
				if mode == 'sine' then
					v = 0.5 + 0.5 * math.sin(ph * math.pi * 2)
				elseif mode == 'pwm' then
					v = (ph < 0.5) and 1 or 0.08
				elseif mode == 'bump' then
					v = math.max(0.06, 1 - math.min(1, ph * 2.5))
				else
					v = ph
				end
				bars[i].Size = UDim2.fromScale(1, math.clamp(v, 0.06, 1))
			end
		end))

	elseif kind == 'steps' then

		local progBg = Instance.new('Frame')
		progBg.Position = UDim2.fromOffset(16, 16)
		progBg.Size = UDim2.new(1, -150, 0, 26)
		progBg.BackgroundColor3 = common.color.tile
		progBg.BorderSizePixel = 0
		progBg.ZIndex = 10
		progBg.Parent = stage
		makeCorner(progBg, 6)

		local progFill = Instance.new('Frame')
		progFill.Size = UDim2.fromScale(0, 1)
		progFill.BackgroundColor3 = common.color.white
		progFill.BorderSizePixel = 0
		progFill.ZIndex = 11
		progFill.Parent = progBg
		makeCorner(progFill, 6)

		local stateLbl = Instance.new('TextLabel')
		stateLbl.Position = UDim2.fromOffset(16, 52)
		stateLbl.Size = UDim2.new(1, -150, 0, 40)
		stateLbl.BackgroundTransparency = 1
		stateLbl.FontFace = common.font.medium
		stateLbl.Text = tr('Stage: IDLE (Reverted to Base)')
		stateLbl.TextColor3 = common.color.textSoft
		stateLbl.TextSize = 12
		stateLbl.TextXAlignment = Enum.TextXAlignment.Left
		stateLbl.ZIndex = 10
		stateLbl.Parent = stage

		local trigBtn = makeMiniBtn(stage, tr('trigger step'), UDim2.new(1, -122, 0.5, -18), UDim2.fromOffset(108, 36))
		trigBtn.BackgroundColor3 = common.color.white
		trigBtn.TextColor3 = common.color.black

		local running, elapsed = false, 0
		trigBtn.MouseButton1Click:Connect(function()
			running = true
			elapsed = 0
		end)
		trackConn(runService.RenderStepped:Connect(function(dt)
			if not running then return end
			elapsed += dt
			local atk, dwl, dcy = 0.35, 0.45, 0.55
			if elapsed < atk then
				local a = elapsed / atk
				local s = (1 - math.cos(a * math.pi)) * 0.5
				progFill.Size = UDim2.fromScale(s, 1)
				stateLbl.Text = string.format('%s (%d%%)', tr('Stage: ATTACK'), math.round(s * 100))
			elseif elapsed < atk + dwl then
				progFill.Size = UDim2.fromScale(1, 1)
				stateLbl.Text = tr('Stage: DWELL (Hold 100%)')
			elseif elapsed < atk + dwl + dcy then
				local a = (elapsed - atk - dwl) / dcy
				local s = 1 - (1 - math.cos(a * math.pi)) * 0.5
				progFill.Size = UDim2.fromScale(s, 1)
				stateLbl.Text = string.format('%s (%d%% -> %s)', tr('Stage: DECAY'), math.round(s * 100), tr('Base'))
			else
				running = false
				progFill.Size = UDim2.fromScale(0, 1)
				stateLbl.Text = tr('Stage: DONE (Cleanly Reverted to Base)')
			end
		end))

	elseif kind == 'tricks' then

		local tiles = {}
		for i = 1, 6 do
			local t = Instance.new('Frame')
			t.Position = UDim2.fromOffset(16 + (i - 1) * 44, 16)
			t.Size = UDim2.fromOffset(36, 36)
			t.BackgroundColor3 = common.color.white
			t.BorderSizePixel = 0
			t.ZIndex = 10
			t.Parent = stage
			makeCorner(t, 6)
			local lbl = Instance.new('TextLabel')
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.Text = tostring(i)
			lbl.TextColor3 = common.color.black
			lbl.TextSize = 12
			lbl.ZIndex = 11
			lbl.Parent = t
			tiles[i] = {frame = t, lbl = lbl}
		end

		local function applyMask(fn)
			for i = 1, 6 do
				local on = fn(i)
				tiles[i].frame.BackgroundColor3 = on and common.color.white or common.color.tile
				tiles[i].lbl.TextColor3 = on and common.color.black or common.color.textDim
			end
		end

		local presets = {
			{name = tr('all'), fn = function() return true end},
			{name = tr('odd'), fn = function(i) return i % 2 == 1 end},
			{name = tr('even'), fn = function(i) return i % 2 == 0 end},
			{name = tr('wings'), fn = function(i) return i == 1 or i == 6 end},
			{name = tr('Center'), fn = function(i) return i == 3 or i == 4 end},
		}
		for idx, p in ipairs(presets) do
			local b = makeMiniBtn(stage, p.name, UDim2.fromOffset(16 + (idx - 1) * 68, 64), UDim2.fromOffset(62, 28))
			b.MouseButton1Click:Connect(function() applyMask(p.fn) end)
		end

	elseif kind == 'lasers' then

		local mode = 'wave'
		local beams = {}
		local fanHolder = Instance.new('Frame')
		fanHolder.Position = UDim2.fromOffset(14, 10)
		fanHolder.Size = UDim2.fromOffset(250, 88)
		fanHolder.BackgroundColor3 = common.color.black
		fanHolder.BorderSizePixel = 0
		fanHolder.ZIndex = 10
		fanHolder.Parent = stage
		makeCorner(fanHolder, 8)

		for i = 1, 12 do
			local line = Instance.new('Frame')
			line.AnchorPoint = Vector2.new(0.5, 1)
			line.Position = UDim2.new(0.5, 0, 1, -6)
			line.Size = UDim2.fromOffset(3, 72)
			line.Rotation = -55 + (i - 1) * 10
			line.BackgroundColor3 = Color3.fromRGB(0, 225, 255)
			line.BorderSizePixel = 0
			line.ZIndex = 11
			line.Parent = fanHolder
			beams[i] = line
		end

		for idx, mName in ipairs({'wave', 'chase', 'fan'}) do
			local b = makeMiniBtn(stage, string.upper(tr(mName)), UDim2.fromOffset(280, 10 + (idx - 1) * 30), UDim2.fromOffset(88, 24))
			b.MouseButton1Click:Connect(function() mode = mName end)
		end

		local tAcc = 0
		trackConn(runService.RenderStepped:Connect(function(dt)
			tAcc += dt
			for i = 1, 12 do
				local on = true
				if mode == 'wave' then
					local c = 6.5 + math.sin(tAcc * 3.5) * 5.2
					on = math.abs(i - c) <= 1.8
				elseif mode == 'chase' then
					local idx = math.floor(tAcc * 10) % 12 + 1
					on = (i == idx)
				end
				beams[i].BackgroundTransparency = on and 0 or 0.88
			end
		end))

	elseif kind == 'gobos' then

		local goboRings = {
			Open = 0,
			Tri = 3,
			Quad = 4,
			Octo = 8,
		}
		local curCount = 4
		local spread = 28
		local dotScale = 8

		local circle = Instance.new('Frame')
		circle.Position = UDim2.fromOffset(24, 10)
		circle.Size = UDim2.fromOffset(86, 86)
		circle.BackgroundColor3 = common.color.black
		circle.BorderSizePixel = 0
		circle.ZIndex = 10
		circle.Parent = stage
		makeCorner(circle, 999)
		makeStroke(circle, common.color.white, 1.5, 0.2)

		local dots = {}
		for i = 1, 8 do
			local d = Instance.new('Frame')
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Size = UDim2.fromOffset(dotScale, dotScale)
			d.BackgroundColor3 = common.color.white
			d.BorderSizePixel = 0
			d.ZIndex = 11
			d.Parent = circle
			makeCorner(d, 999)
			dots[i] = d
		end

		for idx, name in ipairs({'Open', 'Tri', 'Quad', 'Octo'}) do
			local b = makeMiniBtn(stage, tr(name), UDim2.fromOffset(130 + ((idx - 1) % 2) * 76, 12 + math.floor((idx - 1) / 2) * 32), UDim2.fromOffset(70, 26))
			b.MouseButton1Click:Connect(function() curCount = goboRings[name] end)
		end
		local zBtn = makeMiniBtn(stage, tr('zoom') .. ' +/-', UDim2.fromOffset(290, 12), UDim2.fromOffset(92, 26))
		local iBtn = makeMiniBtn(stage, tr('iris') .. ' +/-', UDim2.fromOffset(290, 44), UDim2.fromOffset(92, 26))
		zBtn.MouseButton1Click:Connect(function() spread = (spread == 28) and 18 or 28 end)
		iBtn.MouseButton1Click:Connect(function() dotScale = (dotScale == 8) and 14 or 8 end)

		local angAcc = 0
		trackConn(runService.RenderStepped:Connect(function(dt)
			angAcc += dt * 1.4
			for i = 1, 8 do
				local d = dots[i]
				if curCount == 0 then
					d.Visible = (i == 1)
					d.Position = UDim2.fromScale(0.5, 0.5)
					d.Size = UDim2.fromOffset(spread * 1.7, spread * 1.7)
				elseif i <= curCount then
					d.Visible = true
					local a = angAcc + (i / curCount) * math.pi * 2
					d.Position = UDim2.new(0.5, math.cos(a) * spread, 0.5, math.sin(a) * spread)
					d.Size = UDim2.fromOffset(dotScale, dotScale)
				else
					d.Visible = false
				end
			end
		end))

	elseif kind == 'stage_fx' then

		local lDown, rDown = false, false
		local pyroOn = false
		local truss = Instance.new('Frame')
		truss.AnchorPoint = Vector2.new(0.5, 0.5)
		truss.Position = UDim2.fromOffset(120, 46)
		truss.Size = UDim2.fromOffset(180, 12)
		truss.BackgroundColor3 = common.color.white
		truss.BorderSizePixel = 0
		truss.ZIndex = 11
		truss.Parent = stage
		makeCorner(truss, 4)

		local sparkLbl = Instance.new('TextLabel')
		sparkLbl.Position = UDim2.fromOffset(226, 62)
		sparkLbl.Size = UDim2.fromOffset(180, 26)
		sparkLbl.BackgroundTransparency = 1
		sparkLbl.FontFace = common.font.bold
		sparkLbl.Text = tr('Pyro: STANDBY')
		sparkLbl.TextColor3 = common.color.textDim
		sparkLbl.TextSize = 12
		sparkLbl.TextXAlignment = Enum.TextXAlignment.Left
		sparkLbl.ZIndex = 11
		sparkLbl.Parent = stage

		local function refreshTruss()
			local ly = lDown and 16 or 0
			local ry = rDown and 16 or 0
			truss.Position = UDim2.fromOffset(120, 40 + (ly + ry) * 0.5)
			truss.Rotation = (ry - ly) * 0.9
		end

		local lb = makeMiniBtn(stage, tr('left hoist'), UDim2.fromOffset(226, 12), UDim2.fromOffset(82, 26))
		local rb = makeMiniBtn(stage, tr('right hoist'), UDim2.fromOffset(314, 12), UDim2.fromOffset(86, 26))
		local pb = makeMiniBtn(stage, tr('fire pyro'), UDim2.fromOffset(406, 12), UDim2.fromOffset(78, 26))
		lb.MouseButton1Click:Connect(function() lDown = not lDown; refreshTruss() end)
		rb.MouseButton1Click:Connect(function() rDown = not rDown; refreshTruss() end)
		pb.MouseButton1Click:Connect(function()
			pyroOn = not pyroOn
			sparkLbl.Text = pyroOn and tr('Pyro: FIRING!') or tr('Pyro: KILLED')
			sparkLbl.TextColor3 = pyroOn and Color3.fromRGB(255, 160, 60) or common.color.textDim
		end)

	elseif kind == 'select' then

		local order = {1, 2, 3, 4, 5, 6}
		local seq = {}
		local nodeBtns = {}

		local function refreshOrderUI()
			for i = 1, 6 do
				local pos = table.find(order, i)
				nodeBtns[i].BackgroundColor3 = pos and Color3.fromRGB(160, 165, 178) or Color3.fromRGB(58, 62, 72)
				nodeBtns[i].Text = pos and tostring(pos) or '-'
			end
		end

		for i = 1, 6 do
			local b = makeMiniBtn(stage, tostring(i), UDim2.fromOffset(16 + (i - 1) * 48, 22), UDim2.fromOffset(38, 38))
			makeCorner(b, 999)
			b.TextColor3 = common.color.black
			b.FontFace = common.font.bold
			b.TextSize = 14
			nodeBtns[i] = b
			b.MouseButton1Click:Connect(function()
				if #seq >= 6 or table.find(seq, i) then table.clear(seq) end
				table.insert(seq, i)
				order = table.clone(seq)
				refreshOrderUI()
			end)
		end
		refreshOrderUI()

		local rstBtn = makeMiniBtn(stage, tr('reset'), UDim2.fromOffset(318, 26), UDim2.fromOffset(72, 30))
		rstBtn.MouseButton1Click:Connect(function()
			table.clear(seq)
			order = {1, 2, 3, 4, 5, 6}
			refreshOrderUI()
		end)

		local hint = Instance.new('TextLabel')
		hint.Position = UDim2.fromOffset(16, 70)
		hint.Size = UDim2.new(1, -32, 0, 24)
		hint.BackgroundTransparency = 1
		hint.FontFace = common.font.medium
		hint.Text = tr('click circles in custom paint order to steer the white chase wave!')
		hint.TextColor3 = common.color.textDim
		hint.TextSize = 12
		hint.TextXAlignment = Enum.TextXAlignment.Left
		hint.ZIndex = 10
		hint.Parent = stage

		local tAcc = 0
		trackConn(runService.RenderStepped:Connect(function(dt)
			tAcc += dt
			local activeCount = #order
			if activeCount == 0 then return end
			local stepIdx = math.floor(tAcc * 3.2) % activeCount + 1
			local litUnit = order[stepIdx]
			for i = 1, 6 do
				if i == litUnit then
					nodeBtns[i].BackgroundColor3 = common.color.white
					nodeBtns[i].TextColor3 = common.color.black
				elseif table.find(order, i) then
					nodeBtns[i].BackgroundColor3 = Color3.fromRGB(132, 136, 146)
					nodeBtns[i].TextColor3 = common.color.white
				else
					nodeBtns[i].BackgroundColor3 = Color3.fromRGB(48, 50, 58)
					nodeBtns[i].TextColor3 = common.color.textDim
				end
			end
		end))

	elseif kind == 'groups' then

		local combine = true
		local gSpecs = {
			{name = 'Spots L', units = {1, 2}},
			{name = 'Spots R', units = {7, 8}},
			{name = 'Washes', units = {3, 4, 5, 6}},
		}
		local activeMask = {[1]=true, [2]=true, [7]=true, [8]=true}
		local uBoxes = {}
		for i = 1, 8 do
			local f = Instance.new('TextLabel')
			f.Position = UDim2.fromOffset(16 + (i - 1) * 44, 58)
			f.Size = UDim2.fromOffset(36, 32)
			f.BorderSizePixel = 0
			f.FontFace = common.font.bold
			f.Text = tostring(i)
			f.TextSize = 12
			f.ZIndex = 10
			f.Parent = stage
			makeCorner(f, 6)
			uBoxes[i] = f
		end
		local function redrawMask()
			for i = 1, 8 do
				local on = activeMask[i] == true
				uBoxes[i].BackgroundColor3 = on and common.color.white or common.color.tile
				uBoxes[i].TextColor3 = on and common.color.black or common.color.textDim
			end
		end
		redrawMask()

		for idx, gs in ipairs(gSpecs) do
			local b = makeMiniBtn(stage, gs.name, UDim2.fromOffset(16 + (idx - 1) * 90, 14), UDim2.fromOffset(82, 28))
			b.MouseButton1Click:Connect(function()
				if not combine then table.clear(activeMask) end
				for _, u in ipairs(gs.units) do activeMask[u] = true end
				redrawMask()
			end)
		end
		local combBtn = makeMiniBtn(stage, tr('combine: on'), UDim2.fromOffset(298, 14), UDim2.fromOffset(132, 28))
		combBtn.BackgroundColor3 = common.color.white
		combBtn.TextColor3 = common.color.black
		combBtn.MouseButton1Click:Connect(function()
			combine = not combine
			combBtn.Text = tr(combine and 'combine: on' or 'combine: off')
			combBtn.BackgroundColor3 = combine and common.color.white or common.color.tile
			combBtn.TextColor3 = combine and common.color.black or common.color.textSoft
		end)

	elseif kind == 'color_spectrum' then

		local srcColors = {
			Color3.fromRGB(0, 210, 235),
			Color3.fromRGB(255, 255, 255),
			Color3.fromRGB(235, 65, 185),
		}
		local mode = 'align'
		local sqs = {}
		for i = 1, 6 do
			local f = Instance.new('Frame')
			f.Position = UDim2.fromOffset(16 + (i - 1) * 44, 16)
			f.Size = UDim2.fromOffset(36, 36)
			f.BorderSizePixel = 0
			f.ZIndex = 10
			f.Parent = stage
			makeCorner(f, 999)
			sqs[i] = f
		end
		local function refreshCols()
			for i = 1, 6 do
				local c
				if mode == 'align' then
					local t = (i - 1) / 5
					local seg = t * 2
					local idx = math.min(2, math.floor(seg) + 1)
					c = srcColors[idx]:Lerp(srcColors[idx + 1], seg - math.floor(seg))
				elseif mode == 'pair' then
					c = srcColors[((math.ceil(i / 2) - 1) % 3) + 1]
				elseif mode == 'odd' then
					c = (i % 2 == 1) and srcColors[1] or srcColors[2]
				elseif mode == 'even' then
					c = (i % 2 == 0) and srcColors[1] or srcColors[3]
				else
					local blk = math.clamp(math.ceil(i / 2), 1, 3)
					c = srcColors[blk]
				end
				sqs[i].BackgroundColor3 = c
			end
		end
		refreshCols()
		local modeBtns = {}
		for idx, mName in ipairs({'align', 'pair', 'odd', 'even', 'blocks'}) do
			local b = makeMiniBtn(stage, tr(mName), UDim2.fromOffset(16 + (idx - 1) * 76, 64), UDim2.fromOffset(68, 28))
			modeBtns[mName] = b
			b.MouseButton1Click:Connect(function()
				mode = mName
				refreshCols()
				for k, btn in pairs(modeBtns) do
					btn.BackgroundColor3 = (k == mode) and common.color.white or common.color.tile
					btn.TextColor3 = (k == mode) and common.color.black or common.color.textSoft
				end
			end)
		end
		modeBtns['align'].BackgroundColor3 = common.color.white
		modeBtns['align'].TextColor3 = common.color.black

	elseif kind == 'gifs' then

		local paused = false
		local frameCells = {}
		for r = 0, 3 do
			for c = 0, 3 do
				local idx = r * 4 + c + 1
				local boxC = Instance.new('Frame')
				boxC.Position = UDim2.fromOffset(18 + c * 28, 12 + r * 22)
				boxC.Size = UDim2.fromOffset(24, 18)
				boxC.BackgroundColor3 = common.color.tile
				boxC.BorderSizePixel = 0
				boxC.ZIndex = 10
				boxC.Parent = stage
				makeCorner(boxC, 3)
				local lbl = Instance.new('TextLabel')
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = common.font.bold
				lbl.Text = tostring(idx)
				lbl.TextColor3 = common.color.textDim
				lbl.TextSize = 10
				lbl.ZIndex = 11
				lbl.Parent = boxC
				frameCells[idx] = {f = boxC, l = lbl}
			end
		end
		local infoLbl = Instance.new('TextLabel')
		infoLbl.Position = UDim2.fromOffset(146, 14)
		infoLbl.Size = UDim2.fromOffset(240, 48)
		infoLbl.BackgroundTransparency = 1
		infoLbl.FontFace = common.font.monoBold
		infoLbl.TextColor3 = common.color.white
		infoLbl.TextSize = 12
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.ZIndex = 10
		infoLbl.Parent = stage

		local pBtn = makeMiniBtn(stage, tr('pause'), UDim2.fromOffset(146, 68), UDim2.fromOffset(92, 26))
		pBtn.MouseButton1Click:Connect(function()
			paused = not paused
			pBtn.Text = tr(paused and 'play' or 'pause')
		end)

		local tAcc = 0
		trackConn(runService.RenderStepped:Connect(function(dt)
			if not paused then tAcc += dt end
			local cur = math.floor(tAcc * 8) % 16 + 1
			for i = 1, 16 do
				local active = (i == cur)
				frameCells[i].f.BackgroundColor3 = active and common.color.white or common.color.tile
				frameCells[i].l.TextColor3 = active and common.color.black or common.color.textDim
			end
			infoLbl.Text = string.format('FPR=4 | Rows=4 | Frames=16\nFrame: %d / 16 (FPS: 8)', cur)
		end))

	else

		local desc = Instance.new('TextLabel')
		desc.Position = UDim2.fromOffset(14, 10)
		desc.Size = UDim2.new(1, -28, 0, 42)
		desc.BackgroundTransparency = 1
		desc.FontFace = common.font.medium
		desc.TextColor3 = common.color.white
		desc.TextSize = 12
		desc.TextWrapped = true
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.ZIndex = 10
		desc.Parent = stage

		local chips = {}
		if kind == 'overview' then
			chips = {
				{'Top Bar', 'Tab switcher, Select, Clear, Encoders, Blackout, Record, and Menu.'},
				{'16x8 Grid', 'Drag and resize Pool, Fader, Playback, and Timecode windows.'},
				{'About / Docs', 'Open Credits, Individual Raycast toggle, Legacy Kit Importer, and Docs.'},
			}
		elseif kind == 'rig' then
			chips = {
				{'use/lamps', 'Profile / Spot (beam, gobo, iris, zoom, pan, tilt)'},
				{'use/lamp', 'Moving Wash (with motors) or Static Par (no motors)'},
				{'use/pixels', 'Laser (Beams) or Pixel Matrix / LED Bar (Lights)'},
			}
		elseif kind == 'encoders' then
			chips = {
				{'Pan / Tilt', 'Adjusts beam aim live; Tricks phase fans across units.'},
				{'Locate', 'Snaps selected units to 100% white home position.'},
				{'Click-Block', 'Prevents clicks passing through Encoder to pools behind.'},
			}
		elseif kind == 'textures' then
			chips = {
				{'Wrap Mode', 'Repeats scrolling beam pattern continuously along beam.'},
				{'Stretch Mode', 'Stretches single decal cleanly from lens to target.'},
				{'Emission', 'LightEmission = 1 glows bright; 0 softens atmosphere.'},
			}
		elseif kind == 'migration' then
			chips = {
				{'Page 1: Main', 'Groups, Positions, Intensity, Gobos/Iris, Masters.'},
				{'Page 2: FX', 'Ported Effects + Step Macros + Speed Faders.'},
				{'Page 3: Color', 'Spectrum Wheel + Color Tiles + Color/BPM Faders.'},
			}
		else
			chips = {
				{'Group Pool', 'Stores reusable fixture selections for Effects & Steps.'},
				{'Shift+Click', 'Combines additional Groups into active selection cleanly.'},
				{'Right-Click', 'Opens Edit, Rename, Move, Copy, Keybind, or Delete.'},
			}
		end

		desc.Text = tr(chips[1][2])
		for idx, ch in ipairs(chips) do
			local b = makeMiniBtn(stage, tr(ch[1]), UDim2.fromOffset(14 + (idx - 1) * 124, 58), UDim2.fromOffset(116, 30))
			b.MouseButton1Click:Connect(function()
				desc.Text = tr(ch[2])
			end)
		end
	end

	return box
end

local function getLocalizedDocPages()
	local blurInst = workspace:FindFirstChild('Blur')
	local locMod = (script.Parent and script.Parent:FindFirstChild('Locale'))
		or (blurInst and blurInst.Stages:FindFirstChild('Main') and blurInst.Stages.Main.Runtime.ConsoleApp.Modules:FindFirstChild('Locale'))
	local ldMod = blurInst and blurInst:FindFirstChild('Core') and blurInst.Core:FindFirstChild('LocaleDocs')
	if not locMod or not ldMod then return nil end
	local okL, lEng = pcall(require, locMod)
	local okD, ldTbl = pcall(require, ldMod)
	if not okL or not okD or type(ldTbl) ~= 'table' then return nil end
	local lang = lEng.get and lEng.get() or 'en'
	local base = ldTbl[lang]
	local exMod = blurInst and blurInst:FindFirstChild('Core') and blurInst.Core:FindFirstChild('LocaleDocsExtra')
	if exMod then
		local okE, exTbl = pcall(require, exMod)
		if okE and type(exTbl) == 'table' and type(exTbl[lang]) == 'table' then
			local merged = {}
			if type(base) == 'table' then
				for k, v in base do merged[k] = v end
			end
			for k, v in exTbl[lang] do merged[k] = v end
			return merged
		end
	end
	return base
end

function docs.render(parentFrame, common, ltFn, opts)
	opts = opts or {}
	local function tr(s) return ltFn and ltFn(s) or s end
	local locPages = getLocalizedDocPages()
	local currentHelpKey = opts.helpKey
	local activeConns = {}
	local function trackConn(c)
		table.insert(activeConns, c)
		return c
	end
	local cleanupConn
	cleanupConn = parentFrame.Destroying:Connect(function()
		for _, c in ipairs(activeConns) do
			if c and c.Disconnect then c:Disconnect() end
		end
		table.clear(activeConns)
		if cleanupConn then cleanupConn:Disconnect() end
	end)

	local sidebarWrap = Instance.new('Frame')
	sidebarWrap.Size = UDim2.new(0, 232, 1, 0)
	sidebarWrap.BackgroundColor3 = common.color.bar
	sidebarWrap.BorderSizePixel = 0
	sidebarWrap.ZIndex = 7
	sidebarWrap.Parent = parentFrame
	makeCorner(sidebarWrap, 12)
	makeStroke(sidebarWrap, common.color.stroke, 2, 0.15)

	local searchBox = Instance.new('TextBox')
	searchBox.Position = UDim2.fromOffset(10, 10)
	searchBox.Size = UDim2.new(1, -20, 0, 32)
	searchBox.BackgroundColor3 = common.color.tile
	searchBox.BorderSizePixel = 0
	searchBox.FontFace = common.font.medium
	searchBox.PlaceholderText = tr('search docs...')
	searchBox.PlaceholderColor3 = common.color.textDim
	searchBox.Text = ''
	searchBox.TextColor3 = common.color.white
	searchBox.TextSize = 12
	searchBox.ClearTextOnFocus = false
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 8
	searchBox.Parent = sidebarWrap
	makeCorner(searchBox, 8)
	makeStroke(searchBox, common.color.stroke, 1, 0.25)
	local sbSearchPad = Instance.new('UIPadding')
	sbSearchPad.PaddingLeft = UDim.new(0, 10)
	sbSearchPad.PaddingRight = UDim.new(0, 8)
	sbSearchPad.Parent = searchBox

	local sidebar = Instance.new('ScrollingFrame')
	sidebar.Position = UDim2.fromOffset(0, 48)
	sidebar.Size = UDim2.new(1, 0, 1, -48)
	sidebar.BackgroundTransparency = 1
	sidebar.BorderSizePixel = 0
	sidebar.ScrollBarThickness = 4
	sidebar.ScrollBarImageColor3 = common.color.white
	sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sidebar.CanvasSize = UDim2.new(0, 0, 0, 0)
	sidebar.ZIndex = 7
	sidebar.Parent = sidebarWrap

	local sbPad = Instance.new('UIPadding')
	sbPad.PaddingTop = UDim.new(0, 4)
	sbPad.PaddingBottom = UDim.new(0, 10)
	sbPad.PaddingLeft = UDim.new(0, 10)
	sbPad.PaddingRight = UDim.new(0, 10)
	sbPad.Parent = sidebar

	local sbLayout = Instance.new('UIListLayout')
	sbLayout.Padding = UDim.new(0, 5)
	sbLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sbLayout.Parent = sidebar

	local reader = Instance.new('ScrollingFrame')
	reader.Position = UDim2.fromOffset(244, 0)
	reader.Size = UDim2.new(1, -244, 1, 0)
	reader.BackgroundColor3 = common.color.bar
	reader.BorderSizePixel = 0
	reader.ScrollBarThickness = 5
	reader.ScrollBarImageColor3 = common.color.white
	reader.AutomaticCanvasSize = Enum.AutomaticSize.Y
	reader.CanvasSize = UDim2.new(0, 0, 0, 0)
	reader.ZIndex = 7
	reader.Parent = parentFrame
	makeCorner(reader, 12)
	makeStroke(reader, common.color.stroke, 2, 0.15)

	local rdPad = Instance.new('UIPadding')
	rdPad.PaddingTop = UDim.new(0, 14)
	rdPad.PaddingBottom = UDim.new(0, 14)
	rdPad.PaddingLeft = UDim.new(0, 16)
	rdPad.PaddingRight = UDim.new(0, 16)
	rdPad.Parent = reader

	local rdLayout = Instance.new('UIListLayout')
	rdLayout.Padding = UDim.new(0, 10)
	rdLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rdLayout.Parent = reader

	local widgetConns = {}
	local function trackWidgetConn(c)
		table.insert(widgetConns, c)
		table.insert(activeConns, c)
		return c
	end

	local idToIndex = {}
	for i, pg in ipairs(PAGES) do
		if pg.id then idToIndex[pg.id] = i end
	end

	local sideBtns = {}
	local function renderPage(idx, helpKeyBanner)
		for _, c in ipairs(widgetConns) do
			if c and c.Disconnect then c:Disconnect() end
		end
		table.clear(widgetConns)

		for i, item in ipairs(sideBtns) do
			local sel = (i == idx)
			item.btn.BackgroundColor3 = sel and common.color.white or common.color.tile
			item.btn.TextColor3 = sel and common.color.black or common.color.textSoft
			item.stroke.Color = sel and common.color.white or common.color.stroke
		end

		for _, ch in ipairs(reader:GetChildren()) do
			if not ch:IsA('UIPadding') and not ch:IsA('UIListLayout') then
				ch:Destroy()
			end
		end
		reader.CanvasPosition = Vector2.zero

		local basePage = PAGES[idx]
		if not basePage then return end
		local locP = locPages and (locPages[basePage.id] or locPages[idx])
		local pageTitle = (locP and locP.title) or tr(basePage.title)
		local pageSum = (locP and locP.summary) or tr(basePage.summary)
		local pageSecs = {}
		for si, sec in ipairs(basePage.sections) do
			local lSec = locP and locP.secs and locP.secs[si]
			table.insert(pageSecs, {
				h = (lSec and lSec[1]) or tr(sec.h),
				b = (lSec and lSec[2]) or tr(sec.b),
			})
		end
		local pageEx = nil
		if basePage.example then
			local lEx = locP and locP.example
			pageEx = {
				h = (lEx and lEx[1]) or tr(basePage.example.h),
				b = (lEx and lEx[2]) or tr(basePage.example.b),
			}
		end
		local page = {title = pageTitle, where = basePage.where, summary = pageSum, widget = basePage.widget, sections = pageSecs, example = pageEx}

		if helpKeyBanner and #tostring(helpKeyBanner) > 0 then
			local ctxBanner = Instance.new('TextLabel')
			ctxBanner.LayoutOrder = 0
			ctxBanner.Size = UDim2.new(1, 0, 0, 28)
			ctxBanner.BackgroundColor3 = common.color.tile
			ctxBanner.FontFace = common.font.semiBold
			ctxBanner.Text = `  ?  {tr('focused topic')}: {tr(tostring(helpKeyBanner))}  |  {tr("close 'x' to return to editor")}`
			ctxBanner.TextColor3 = common.color.white
			ctxBanner.TextSize = 12
			ctxBanner.TextXAlignment = Enum.TextXAlignment.Left
			ctxBanner.ZIndex = 8
			ctxBanner.Parent = reader
			makeCorner(ctxBanner, 8)
			makeStroke(ctxBanner, common.color.white, 1.5, 0.35)
		end

		local pTitle = Instance.new('TextLabel')
		pTitle.LayoutOrder = 1
		pTitle.Size = UDim2.new(1, 0, 0, 28)
		pTitle.BackgroundTransparency = 1
		pTitle.FontFace = common.font.bold
		pTitle.Text = tr(page.title)
		pTitle.TextColor3 = common.color.white
		pTitle.TextSize = 21
		pTitle.TextXAlignment = Enum.TextXAlignment.Left
		pTitle.ZIndex = 8
		pTitle.Parent = reader

		local whereLbl = Instance.new('TextLabel')
		whereLbl.LayoutOrder = 2
		whereLbl.Size = UDim2.new(1, 0, 0, 20)
		whereLbl.BackgroundTransparency = 1
		whereLbl.FontFace = common.font.monoBold
		whereLbl.Text = string.upper(tr('where')) .. ': ' .. page.where
		whereLbl.TextColor3 = common.color.textDim
		whereLbl.TextSize = 12
		whereLbl.TextXAlignment = Enum.TextXAlignment.Left
		whereLbl.ZIndex = 8
		whereLbl.Parent = reader

		local pSum = Instance.new('TextLabel')
		pSum.LayoutOrder = 3
		pSum.Size = UDim2.new(1, 0, 0, 0)
		pSum.AutomaticSize = Enum.AutomaticSize.Y
		pSum.BackgroundTransparency = 1
		pSum.FontFace = common.font.medium
		pSum.Text = page.summary
		pSum.TextColor3 = common.color.textSoft
		pSum.TextSize = 14
		pSum.TextWrapped = true
		pSum.TextXAlignment = Enum.TextXAlignment.Left
		pSum.ZIndex = 8
		pSum.Parent = reader

		local function addCard(layoutOrd, heading, bodyTxt, isExample)
			local card = Instance.new('Frame')
			card.LayoutOrder = layoutOrd
			card.Size = UDim2.new(1, 0, 0, 0)
			card.AutomaticSize = Enum.AutomaticSize.Y
			card.BackgroundColor3 = isExample and Color3.fromRGB(28, 32, 42) or common.color.tile
			card.BorderSizePixel = 0
			card.ZIndex = 8
			card.Parent = reader
			makeCorner(card, 10)
			makeStroke(card, isExample and common.color.white or common.color.stroke, 1.5, isExample and 0.25 or 0.25)

			local scPad = Instance.new('UIPadding')
			scPad.PaddingTop = UDim.new(0, 10)
			scPad.PaddingBottom = UDim.new(0, 10)
			scPad.PaddingLeft = UDim.new(0, 12)
			scPad.PaddingRight = UDim.new(0, 12)
			scPad.Parent = card

			local scLayout = Instance.new('UIListLayout')
			scLayout.Padding = UDim.new(0, 5)
			scLayout.SortOrder = Enum.SortOrder.LayoutOrder
			scLayout.Parent = card

			local hLbl = Instance.new('TextLabel')
			hLbl.LayoutOrder = 1
			hLbl.Size = UDim2.new(1, 0, 0, 20)
			hLbl.BackgroundTransparency = 1
			hLbl.FontFace = common.font.bold
			hLbl.Text = tr(heading)
			hLbl.TextColor3 = common.color.white
			hLbl.TextSize = 15
			hLbl.TextXAlignment = Enum.TextXAlignment.Left
			hLbl.ZIndex = 9
			hLbl.Parent = card

			local bLbl = Instance.new('TextLabel')
			bLbl.LayoutOrder = 2
			bLbl.Size = UDim2.new(1, 0, 0, 0)
			bLbl.AutomaticSize = Enum.AutomaticSize.Y
			bLbl.BackgroundTransparency = 1
			bLbl.FontFace = common.font.regular
			bLbl.Text = bodyTxt
			bLbl.TextColor3 = common.color.textSoft
			bLbl.TextSize = 13
			bLbl.TextWrapped = true
			bLbl.TextXAlignment = Enum.TextXAlignment.Left
			bLbl.LineHeight = 1.25
			bLbl.ZIndex = 9
			bLbl.Parent = card
		end

		for sIdx, sec in ipairs(page.sections) do
			addCard(3 + sIdx, sec.h, sec.b, false)
		end

		if page.example then
			addCard(50, page.example.h, page.example.b, true)
		end

		if page.widget then
			buildWidget(reader, page.widget, common, trackWidgetConn, tr)
		end
	end

	for i, page in ipairs(PAGES) do
		local locP = locPages and (locPages[page.id] or locPages[i])
		local dispTitle = (locP and locP.title) or tr(page.title)
		local sbBtn = Instance.new('TextButton')
		sbBtn.LayoutOrder = i
		sbBtn.Size = UDim2.new(1, 0, 0, 32)
		sbBtn.BackgroundColor3 = common.color.tile
		sbBtn.AutoButtonColor = false
		sbBtn.FontFace = common.font.semiBold
		sbBtn.Text = '  ' .. dispTitle
		sbBtn.TextColor3 = common.color.textSoft
		sbBtn.TextSize = 12
		sbBtn.TextTruncate = Enum.TextTruncate.AtEnd
		sbBtn.TextXAlignment = Enum.TextXAlignment.Left
		sbBtn.BorderSizePixel = 0
		sbBtn.ZIndex = 8
		sbBtn.Parent = sidebar
		makeCorner(sbBtn, 8)
		local sbStroke = makeStroke(sbBtn, common.color.stroke, 1.5, 0.25)
		local blob = string.lower(table.concat({page.id or '', page.title or '', page.summary or '', page.keywords or '', dispTitle or ''}, ' '))
		table.insert(sideBtns, {btn = sbBtn, stroke = sbStroke, searchBlob = blob})
		sbBtn.MouseButton1Click:Connect(function()
			currentHelpKey = nil
			renderPage(i, nil)
		end)
	end

	trackConn(searchBox:GetPropertyChangedSignal('Text'):Connect(function()
		local q = string.lower(searchBox.Text or ''):gsub('^%s+', ''):gsub('%s+$', '')
		for _, item in ipairs(sideBtns) do
			item.btn.Visible = (#q == 0) or (item.searchBlob:find(q, 1, true) ~= nil)
		end
	end))

	local function openTopic(topicOrIdx, helpKey)
		local idx = tonumber(topicOrIdx) or idToIndex[tostring(topicOrIdx)] or 1
		currentHelpKey = helpKey
		renderPage(idx, helpKey)
	end

	openTopic(opts.initialTopic or 1, currentHelpKey)
	return {openTopic = openTopic}
end

return docs
