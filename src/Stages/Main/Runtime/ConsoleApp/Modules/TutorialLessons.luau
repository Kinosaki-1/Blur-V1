--[[
  45 interactive step-by-step lessons for blur v1 (Beginner -> Intermediate -> Advanced)
  Every lesson uses TutorialEngine's smooth white UIStroke pulse, free-space ghost animations,
  smart pill positioning (bottom / aboveEncoder / right), and task-driven auto-advance or Next.
]]
local lessons = {
	-- =========================================================================
	-- CATEGORY 1: CONSOLE & WINDOW MANAGEMENT (1 - 6)
	-- =========================================================================
	{
		id = 'win_move_copy', num = 1, category = 'Console & Windows', level = 'Beginner',
		title = 'Window Editing: Move, Resize & Copy',
		summary = 'Learn how to move, resize, duplicate, or delete existing windows on your grid.',
		steps = {
			{title = 'Right-Click a Window Header', desc = 'Right-click the glowing top header bar of a window on your grid to open Window Options.', dock = 'bottom', mode = 'win_header'},
			{title = 'Choose Move or Copy', desc = 'Click "move" to relocate/resize the window, or "copy" to duplicate the window and all its slots onto free cells.', dock = 'right', mode = 'modal_btn', needle = 'move'},
			{title = 'Drag New Size on Free Grid', desc = 'Click and drag on an empty part of the grid. The tutorial hides while you drag so you see the exact green cell outline.', dock = 'bottom', mode = 'draw_window'},
			{title = 'Click Accept Checkmark', desc = 'Click the glowing green Checkmark (Accept) in the top bar to lock the window into its new spot!', dock = 'bottom', mode = 'ref', ref = 'drawOkBtn'},
		},
	},
	{
		id = 'rename_recolor', num = 2, category = 'Console & Windows', level = 'Beginner',
		title = 'Rename & Recolor Windows and Tiles',
		summary = 'Organize your showfile visually by renaming and color-coding windows and slots.',
		steps = {
			{title = 'Right-Click Window Header', desc = 'Right-click the glowing window header bar (or right-click any saved tile) to open its context menu.', dock = 'bottom', mode = 'win_header'},
			{title = 'Rename or Recolor', desc = 'Click "rename" to give it a clear show name, or "recolor" to pick a new HSV color. Color-coding makes live busking twice as fast!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'pages_tabs', num = 3, category = 'Console & Windows', level = 'Beginner',
		title = 'Pages & Tabs Organization',
		summary = 'Build multi-page tabs (e.g. Fixtures, Effects, Visuals, Audio) cleanly.',
		steps = {
			{title = 'Open Tabs Drawer', desc = 'Click the glowing "Tabs" button in the top header to view your show tabs.', dock = 'bottom', mode = 'ref', ref = 'tabsBtn', advanceOn = 'tutorialTabsOpened'},
			{title = 'Create or Switch a Tab', desc = 'Click "+" to create a new Tab, or click an existing Tab pill to jump between show sections.', dock = 'bottom', mode = 'explain'},
			{title = 'Use Page Strip (1-5)', desc = 'Notice the Page buttons (1, 2, 3, +) next to Tabs in the top header! Click "+" on the page strip to add extra pages inside any Tab.', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'viewport_modes', num = 4, category = 'Console & Windows', level = 'Beginner',
		title = 'Multi-Screen Viewport Modes (Win+P)',
		summary = 'Switch between 3D SurfaceGui screens, Extend, Duplicate, and Docked ScreenGui.',
		steps = {
			{title = 'Open Control Menu', desc = 'Click the glowing "Control" button in the top bar.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn', advanceOn = 'tutorialMenuOpened'},
			{title = 'Open Viewport (Win+P)', desc = 'Click "viewport" in the second row of the Control menu (or press Win+P / KP9).', dock = 'bottom', mode = 'ref', ref = 'p2Vp'},
			{title = 'Choose Display Mode', desc = 'Extend lets each screen show a different page; Duplicate mirrors one console across all screens; Docked snaps panels neatly to your 2D monitor.', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'show_mode_lock', num = 5, category = 'Console & Windows', level = 'Beginner',
		title = 'Show Mode & 4-Corner Desk Lock',
		summary = 'Prevent accidental edits or lock the console away from guests during a live show.',
		steps = {
			{title = 'Open Tools Palette (F2)', desc = 'Click the glowing "Tools" button (or press F2 / ~) to open the Quick Command & Tools palette.', dock = 'bottom', mode = 'ref', ref = 'toolsBtn'},
			{title = 'Lock Layout (Show Mode)', desc = 'Click "Lock Layout (Show Mode)" to disable moving, deleting, or editing windows while still letting you trigger cues and faders.', dock = 'right', mode = 'modal_btn', needle = 'lock layout'},
			{title = 'Screen Lock (4-Corner Unlock)', desc = 'Need to step away? Use "Screen Lock (Desk Lock)" in Tools. To unlock, click all 4 corners of the screen in order!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'client_language', num = 6, category = 'Console & Windows', level = 'Beginner',
		title = 'Switching Console Language (11 Languages)',
		summary = 'Change your personal UI language anytime without affecting other operators.',
		steps = {
			{title = 'Open Control Menu', desc = 'Click the glowing "Control" button in the top bar.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn', advanceOn = 'tutorialMenuOpened'},
			{title = 'Open Language', desc = 'Click "language" in the Control menu.', dock = 'bottom', mode = 'ref', ref = 'p2Lang'},
			{title = 'Pick Any Language', desc = 'Blur supports 11 languages (en, es, ru, hi, ro, zh, pt, de, tr, id, nl). Changing it is client-only so teammates keep their own language.', dock = 'right', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 2: SELECTIONS, GROUPS & RIG BASICS (7 - 11)
	-- =========================================================================
	{
		id = 'edit_groups', num = 7, category = 'Selections & Groups', level = 'Beginner',
		title = 'Editing & Updating Saved Groups',
		summary = 'Add/remove fixtures in an existing Group tile, rename it, or recolor it.',
		steps = {
			{title = 'Select New Fixtures', desc = 'Open Control -> Select Fixtures (or click a Group) to build the new fixture selection you want to save.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
			{title = 'Right-Click Existing Group Tile', desc = 'Right-click your saved Group tile inside the Groups pool to edit its fixtures, rename it, or recolor it.', dock = 'bottom', mode = 'explain'},
			{title = 'Save Updated Group', desc = 'Choose "edit" / "update selections" and click Accept to overwrite that group tile without rebuilding your effects!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'matricks_selection', num = 8, category = 'Selections & Groups', level = 'Intermediate',
		title = 'Blurtricks (Groups, Blocks, Wings)',
		summary = 'Subdivide selections into repeating Groups, solid Blocks, Wings, or Shuffle.',
		steps = {
			{title = 'Open Control Menu', desc = 'Click the glowing "Control" button in the top bar.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn', advanceOn = 'tutorialMenuOpened'},
			{title = 'Open Encoders', desc = 'Click "encoders" (KP5).', dock = 'bottom', mode = 'ref', ref = 'encBtn'},
			{title = 'Switch to Blurtricks Tab', desc = 'At the top of the Encoder drawer, click the "Blurtricks" / "Tricks" tab.', dock = 'aboveEncoder', mode = 'explain'},
			{title = 'Test Groups, Blocks & Wings', desc = 'Set Groups=2 to split into 2 halves, Blocks=2 to pair adjacent lights, or Wings=2 to mirror symmetrically from center!', dock = 'aboveEncoder', mode = 'explain'},
		},
	},
	{
		id = 'align_fanning', num = 9, category = 'Selections & Groups', level = 'Intermediate',
		title = 'Align & Fanning Fixtures',
		summary = 'Fan Pan, Tilt, Dimmer, or Color smoothly across fixtures using Align modes.',
		steps = {
			{title = 'Select Multiple Fixtures', desc = 'Select at least 3 moving heads or wash fixtures.', dock = 'bottom', mode = 'explain'},
			{title = 'Open Encoders -> Tricks -> Align', desc = 'Open Encoders, switch to the Tricks tab, and pick an Align mode (Left, Right, Center, Mirror).', dock = 'aboveEncoder', mode = 'explain'},
			{title = 'Drag Pan or Tilt', desc = 'Switch back to Attributes (Position 2/6) and drag Pan! Instead of moving together, the fixtures fan out smoothly around your Align anchor.', dock = 'aboveEncoder', mode = 'explain'},
		},
	},
	{
		id = 'locate_highlight_blind', num = 10, category = 'Selections & Groups', level = 'Intermediate',
		title = 'Locate, Highlight, Blind & Freeze',
		summary = 'Master live programming states: test beams safely without ruining the live stage.',
		steps = {
			{title = 'Locate Selected Fixtures', desc = 'Right-click a fixture or use Locate in the programmer to snap selected lights to 100% white at home position.', dock = 'bottom', mode = 'explain'},
			{title = 'Toggle BLIND Mode', desc = 'Look at the "BLIND" pill in the top header! Turning BLIND on lets you build cues and positions invisibly without outputting to the stage.', dock = 'bottom', mode = 'explain'},
			{title = 'Toggle FREEZE & Highlight', desc = '"FREEZE" locks your manual programmer values so running cues/playbacks cannot override them. "Highlight" solos one fixture at a time while stepping.', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'oops_patch_sheet', num = 11, category = 'Selections & Groups', level = 'Beginner',
		title = 'Oops (Undo), Clear & Fixture Patch Sheet',
		summary = 'Undo mistakes instantly and invert Pan/Tilt for inverted hung fixtures.',
		steps = {
			{title = 'Oops (Undo Programmer)', desc = 'Press Oops (or bind Oops to a key) to revert your last dimmer/position/color programmer change cleanly.', dock = 'bottom', mode = 'explain'},
			{title = 'Open Tools -> Fixture Patch Sheet', desc = 'Click "Tools" in the top bar and open "Fixture Patch Sheet".', dock = 'bottom', mode = 'ref', ref = 'toolsBtn'},
			{title = 'Identify & Invert Pan/Tilt', desc = 'In the Patch Sheet, click "Identify" to blink a physical fixture on stage, or toggle Invert Pan / Invert Tilt if a head is hung upside down.', dock = 'right', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 3: FADERS & LIVE BUSKING CONTROL (12 - 17)
	-- =========================================================================
	{
		id = 'fader_grand_master', num = 12, category = 'Faders & Busking', level = 'Beginner',
		title = 'Create a Faders Window & Grand Master',
		summary = 'Draw a fader bank and bind a master dimmer fader for your entire rig.',
		steps = {
			{title = 'Right-Click Empty Grid', desc = 'Right-click an empty spot on the grid to open the New Window picker.', dock = 'bottom', mode = 'right_click_grid', advanceOn = 'tutorialGridPickerOpened'},
			{title = 'Select "fader"', desc = 'Click the glowing "fader" tile.', dock = 'bottom', mode = 'modal_btn', needle = 'fader', lock = true, advanceOn = 'tutorialDrawStarted'},
			{title = 'Draw the Faders Window', desc = 'Click and drag on the grid (make it tall enough, e.g. 3-4 rows high, so fader sliders have smooth travel!).', dock = 'bottom', mode = 'draw_window'},
			{title = 'Accept & Name Faders Window', desc = 'Click the green Accept icon, name it "Masters", and pick a color.', dock = 'bottom', mode = 'ref', ref = 'drawOkBtn', advanceOn = 'tutorialDrawAccepted'},
			{title = 'Add Grand Master Fader', desc = 'Click "+" in your new Faders window, choose "Grand Master", accept, and drag the slider up and down!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'fader_group_master', num = 13, category = 'Faders & Busking', level = 'Beginner',
		title = 'Linking a Group Master Fader',
		summary = 'Control the brightness of one specific fixture group live with a dedicated fader.',
		steps = {
			{title = 'Click "+" on a Faders Window', desc = 'Click an empty "+" slot in your Faders window.', dock = 'bottom', mode = 'explain'},
			{title = 'Choose "Group Master"', desc = 'Select "Group Master" in the fader target menu.', dock = 'right', mode = 'modal_btn', needle = 'group master'},
			{title = 'Right-Click Your Group Tile on Grid', desc = 'Blur enters Slot Pick Mode! Click or right-click any Group tile on your grid, then click Accept in the top bar.', dock = 'bottom', mode = 'explain'},
			{title = 'Test Live Scaling', desc = 'Drag your Group Master fader down to 0% and back up to 100% — only that group scales smoothly!', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'fader_effect_link', num = 14, category = 'Faders & Busking', level = 'Intermediate',
		title = 'Linking Effects to a Fader (Mix / Speed)',
		summary = 'Bind any effect slot to a fader so you can fade effect size or speed in real time.',
		steps = {
			{title = 'Click "+" in Your Faders Window', desc = 'Click an empty "+" fader slot.', dock = 'bottom', mode = 'explain'},
			{title = 'Choose "Effect" Target', desc = 'Select Effect Mix (or Effect Rate / Size) in the fader wizard.', dock = 'right', mode = 'modal_btn', needle = 'effect'},
			{title = 'Pick the Effect Tile on Canvas', desc = 'Click or right-click your saved Effect tile on the grid and click Accept in the top bar.', dock = 'bottom', mode = 'explain'},
			{title = 'Scrub Live!', desc = 'Turn the effect ON and drag the fader! At 0% the effect fades smoothly out; at 100% it runs at full amplitude.', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'fader_speedmaster', num = 15, category = 'Faders & Busking', level = 'Intermediate',
		title = 'Creating & Syncing a Speedmaster Fader',
		summary = 'Control the BPM of multiple effects and chases from a single Speedmaster.',
		steps = {
			{title = 'Add a Speedmaster Fader', desc = 'Click "+" in a Faders window and choose "Speedmaster". Name it "Speed 1".', dock = 'right', mode = 'explain'},
			{title = 'Link an Effect to Speedmaster', desc = 'Right-click an Effect -> Edit -> open "bpm" -> choose "Link to Speedmaster" and pick your Speedmaster fader on the grid!', dock = 'right', mode = 'explain'},
			{title = 'Use Multiplier, Pause & Tap', desc = 'Right-click or use the Speedmaster controls to double-time (2x), half-time (0.5x), Pause, or Tap BPM live — all synced across every operator!', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'fader_customize', num = 16, category = 'Faders & Busking', level = 'Beginner',
		title = 'Fader Renaming, Recoloring & Rebinding',
		summary = 'Right-click fader slots to relabel, color-code, or swap their linked target.',
		steps = {
			{title = 'Right-Click Any Fader Slot', desc = 'Right-click the label or tile of any existing fader.', dock = 'bottom', mode = 'explain'},
			{title = 'Edit, Rename or Recolor', desc = 'You can swap its target (Grand Master, Group, Effect, Speedmaster), rename it, or give it a bright color.', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'prog_sweep_timing', num = 17, category = 'Faders & Busking', level = 'Intermediate',
		title = 'Program Fade Time & Sweep Timing',
		summary = 'Make live manual color and position changes glide smoothly instead of snapping.',
		steps = {
			{title = 'Open Control -> Encoders', desc = 'Open Encoders and look at the Program Time / Fade timing controls.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
			{title = 'Set Fade & Sweep Timing', desc = 'Set a fade time (e.g. 1.5s) and choose a sweep direction (Left, Right, Center, Wings). Now clicking Color or Position presets sweeps gracefully across the rig!', dock = 'aboveEncoder', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 4: PALETTES, PRESETS & RECORD MODES (18 - 23)
	-- =========================================================================
	{
		id = 'intensity_iris_gobo', num = 18, category = 'Palettes & Presets', level = 'Beginner',
		title = 'Intensity, Iris & Gobo Palettes',
		summary = 'Build instant one-tap dimmer levels, beam iris sizes, and spinning gobos.',
		steps = {
			{title = 'Draw Intensity / Iris / Gobo Windows', desc = 'Right-click an empty grid area and create an "intensity", "iris", or "gobo" window.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Store Quick-Recall Tiles', desc = 'Click "+" inside the window to store presets like Full (100%), Half (50%), Tight Iris (15%), or a Gobo pattern + Gobo Spin speed!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'color_palettes', num = 19, category = 'Palettes & Presets', level = 'Beginner',
		title = 'Color Palettes & Multi-Color Spreads',
		summary = 'Create single-color presets or multi-color gradients & alternating looks.',
		steps = {
			{title = 'Create a "color" Window', desc = 'Right-click the grid -> pick "color" -> draw and name your Colors pool.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Add Multi-Color Preset', desc = 'Click "+" in the Colors pool. You can add 1 color or multiple colors and choose Spread Mode: All, Gradient, Wings, or Alternating!', dock = 'right', mode = 'explain'},
			{title = 'Fire on Selected Fixtures', desc = 'Select a Group, then tap your Color tile to paint all fixtures (or every LED pixel on bars) instantly.', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'position_aim_3d', num = 20, category = 'Palettes & Presets', level = 'Intermediate',
		title = 'Position Palettes & 1-Click 3D Aim',
		summary = 'Save pan/tilt presets and auto-converge moving heads onto any point on stage.',
		steps = {
			{title = 'Create a "position" Window', desc = 'Right-click the grid -> pick "position" -> draw and name your Positions pool.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Try Tools -> 1-Click Aim at 3D Point', desc = 'Select fixtures, open Tools -> "1-Click Aim at 3D Point", and click anywhere in 3D space! Every head auto-calculates its exact Pan & Tilt to hit that spot.', dock = 'bottom', mode = 'ref', ref = 'toolsBtn'},
			{title = 'Store into Position Pool', desc = 'Click "+" in your Positions pool to save that look with optional fade time!', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'texture_presets', num = 21, category = 'Palettes & Presets', level = 'Intermediate',
		title = 'Beam Texture Presets',
		summary = 'Swap volumetric beam textures and beam spreads live across fixtures.',
		steps = {
			{title = 'Create a "texture" Window', desc = 'Right-click the grid -> pick "texture" -> draw and name your Textures pool.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Store & Apply Texture', desc = 'Click "+" to choose a beam texture asset and apply it to any selected moving heads or washes.', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'sweep_lh_colors', num = 22, category = 'Palettes & Presets', level = 'Intermediate',
		title = 'Sweep L & Sweep H Master Colors',
		summary = 'Change the global Low and High colors used by Color Sweeps and Crowd glowsticks.',
		steps = {
			{title = 'Open Encoders -> Color Page', desc = 'Open Encoders and click the "1/6" pill until you reach Color (3/6).', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
			{title = 'Set Sweep L & Sweep H', desc = 'Pick your Low (L) and High (H) colors! Any Effect using "color sweep" and Crowd Glowsticks in Sweep mode instantly follow these two colors.', dock = 'aboveEncoder', mode = 'explain'},
		},
	},
	{
		id = 'record_mode', num = 23, category = 'Palettes & Presets', level = 'Intermediate',
		title = 'Record Mode (Live Programmer Capture)',
		summary = 'Capture your active stage look directly into pools without opening menus.',
		steps = {
			{title = 'Open Control -> Record', desc = 'Click Control -> "record" (KP2). Notice the red indicator dot on Control!', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
			{title = 'Tap Any Target Slot', desc = 'While Record is armed, clicking any "+" or existing Position/Color/Step tile captures your current programmer state straight into it!', dock = 'bottom', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 5: EFFECTS, CUSTOM GRAPHS & 3D CASCADING (24 - 29)
	-- =========================================================================
	{
		id = 'custom_graph_creator', num = 24, category = 'Effects & 3D Cascading', level = 'Intermediate',
		title = 'Custom Graph Creator (Waveform Editor)',
		summary = 'Draw your own custom curve for dimmer pulses, chases, and sweeps.',
		steps = {
			{title = 'Open an Effect -> Form', desc = 'Edit or create a custom effect, then click the "form" button inside the Effect Editor.', dock = 'right', mode = 'explain'},
			{title = 'Open Custom Graph Creator', desc = 'Choose "Custom Graph" to launch the interactive Graph Editor!', dock = 'right', mode = 'modal_btn', needle = 'custom'},
			{title = 'Plot & Curve Points', desc = 'Click on the graph to add keyframes, drag points to sculpt spikes or smooth ramps, and click Accept to save the waveform.', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'multi_layer_effects', num = 25, category = 'Effects & 3D Cascading', level = 'Intermediate',
		title = 'Multi-Layer Effects (Stacking Attributes)',
		summary = 'Combine Dimmer + Tilt + Color waves inside a single Effect tile.',
		steps = {
			{title = 'Open Effect Editor Layer Controls', desc = 'Look at the top-left Layer pill inside the Effect Editor.', dock = 'right', mode = 'explain'},
			{title = 'Add or Duplicate Layers', desc = 'Click "+" to add a fresh layer (or the Duplicate icon to copy the current layer). Set Layer 1 to Dim and Layer 2 to Tilt!', dock = 'right', mode = 'explain'},
			{title = 'Switch Layers (Left / Right Click)', desc = 'Left-click the "Layer 1/2" header to go forward, Right-click to go back! Both layers run synchronized on one tile.', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'cascade_3d', needs = {'cascade'}, num = 26, category = 'Effects & 3D Cascading', level = 'Advanced',
		title = '3D Cascading (Spatial Ripple Engine)',
		summary = 'Drop 3D point emitters in a mini stage viewport and radiate color/dimmer ripples!',
		steps = {
			{title = 'Create a 3D Cascading Effect', desc = 'Click "+" in an Effects window and choose "3D Cascading (Spatial Ripple)".', dock = 'right', mode = 'explain'},
			{title = 'Move & Rotate Emitters in 3D', desc = 'Inside the mini 3D Viewport, use Select, Move, and Rotate gizmos to place 1 or more emitters anywhere on your stage.', dock = 'right', mode = 'explain'},
			{title = 'Shapes, Main vs Pixel & Open Block', desc = 'Pick Circle, Square, or Cross; switch Main (whole fixture) vs Pixel (per-LED cell!); toggle Open Block for crisp non-mixing color stripes or multi-stop Gradients!', dock = 'right', mode = 'explain'},
			{title = 'Bind to Fader', desc = 'Link the cascade expansion or wet/dry mix directly to a Fader to manually scrub ripples across the stage!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'follow_engine', num = 27, category = 'Effects & 3D Cascading', level = 'Intermediate',
		title = 'Follow Modes (Pointer & Player Tracking)',
		summary = 'Make moving heads follow your mouse cursor or track a performer live!',
		steps = {
			{title = 'Create a "follow" Window', desc = 'Right-click empty grid -> "follow" -> draw and name it.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Add Pointer or Player Follow', desc = 'Click "+" -> pick Target Group -> choose Pointer Follow (lights track your 3D mouse raycast) or Player Follow (tracks any player on stage)!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'stomp_trigger_modes', num = 28, category = 'Effects & 3D Cascading', level = 'Intermediate',
		title = 'Trigger Modes (Toggle, Hold, Flash, Fade) & Stomp',
		summary = 'Set flash buttons for drops and use Stomp to cleanly override running effects.',
		steps = {
			{title = 'Right-Click an Effect Tile', desc = 'Right-click any saved Effect tile to change its Trigger Mode.', dock = 'bottom', mode = 'explain'},
			{title = 'Pick Toggle, Hold, Flash, or Fade', desc = 'Flash fires while held (great for strobe drops!); Toggle stays on until clicked again; Fade smoothly ramps in/out.', dock = 'right', mode = 'explain'},
			{title = 'Using Stomp', desc = 'Use Stomp in effects/playbacks when you want a static look or new cue to stop underlying waves on those fixtures.', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'preset_effects_lib', num = 29, category = 'Effects & 3D Cascading', level = 'Beginner',
		title = 'Built-In Effect Presets',
		summary = 'Start fast with ready-made Ballyhoo, Rainbow, Dim Chase, and Strobe presets.',
		steps = {
			{title = 'Select a Group First', desc = 'Click any Group tile on your grid.', dock = 'bottom', mode = 'explain'},
			{title = 'Click "+" -> Preset Effect', desc = 'Click "+" on your Effects pool and browse the built-in presets! You can still right-click -> Edit any preset afterward to tweak it.', dock = 'right', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 6: CUES, PLAYBACKS, TIMECODE & MACROS (30 - 34)
	-- =========================================================================
	{
		id = 'step_sequencers', num = 30, category = 'Cues, Playbacks & Timecode', level = 'Intermediate',
		title = 'Step Sequencers (Cue Stacks)',
		summary = 'Build multi-cue sequences with custom Fade, Delay, and Auto-Advance Wait times.',
		steps = {
			{title = 'Create a "step" Window', desc = 'Right-click empty grid -> "step" -> draw and name your Cue Stack pool.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Record Multiple Cues', desc = 'Click "+" -> Step Editor. Add Cue 1, Cue 2, Cue 3, each storing Positions, Colors, Dimmer, and Fade/Wait timings!', dock = 'right', mode = 'explain'},
			{title = 'Trigger Go / Back', desc = 'Click the Step tile to step forward cue-by-cue (or enable Auto-Loop for an automatic chase).', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'playbacks_flash_swop', num = 31, category = 'Cues, Playbacks & Timecode', level = 'Intermediate',
		title = 'Playback Executors (Go, Flash, Swop)',
		summary = 'Run stacked playbacks with solo Swop and instant Flash override.',
		steps = {
			{title = 'Create a "playback" Window', desc = 'Right-click empty grid -> "playback" -> draw and name it.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Link a Cue/Step & Test Swop', desc = 'Link a step or look into a playback slot. Flash bumps it to 100%; Swop solos that playback while dimming everything else!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'bpm_clock_atmo', num = 32, category = 'Cues, Playbacks & Timecode', level = 'Beginner',
		title = 'BPM Tap, Clock & Atmosphere Moods',
		summary = 'Sync live beats with Tap Tempo and switch stadium/club time-of-day & haze.',
		steps = {
			{title = 'Create "bpm" & "clock" Windows', desc = 'Right-click grid -> add a "bpm" window (Tap Tempo) or "clock" window.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Open Control -> Clock & Tools -> Atmosphere', desc = 'Use Control -> Clock for Lighting.ClockTime, or Tools -> Atmosphere & Mood Presets for instant Warehouse, Club Haze, Sunset, or Daylight!', dock = 'bottom', mode = 'ref', ref = 'toolsBtn'},
		},
	},
	{
		id = 'timecode_shows', num = 33, category = 'Cues, Playbacks & Timecode', level = 'Advanced',
		title = 'Timecode Show Timeline',
		summary = 'Program frame-accurate automated shows synced directly to a song.',
		steps = {
			{title = 'Create a "timecode" Window', desc = 'Right-click empty grid -> "timecode" -> draw and name it.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Open Timecode Editor & Pick Song', desc = 'Click "+" -> assign a Song from your Songs pool -> scrub the waveform timeline.', dock = 'right', mode = 'explain'},
			{title = 'Drop Cue, Effect, Laser & Pyro Markers', desc = 'Click on any timestamp to drop Events (Effects, Positions, Pyro, Lasers, Macros, Cams). Hit Play to watch the whole show fire automatically!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'macros_engine', needs = {'macros'}, num = 34, category = 'Cues, Playbacks & Timecode', level = 'Intermediate',
		title = 'Macros (Step & Node Automation)',
		summary = 'Chain blackout, BPM waits, pyro bursts, songs, and chat commands into 1 button.',
		steps = {
			{title = 'Create a "macros" Window', desc = 'Right-click empty grid -> "macros" -> draw and name it.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Build a Macro Sequence', desc = 'Click "+" -> choose Step Macro or Node Macro. Add actions like "blackout on", "wait 2b" (2 beats!), "pyro", "slot", or "command".', dock = 'right', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 7: LASERS, PYRO, VISUALS & HARDWARE (35 - 41)
	-- =========================================================================
	{
		id = 'laser_live_control', num = 35, category = 'Lasers, Pyro & Visuals', level = 'Intermediate',
		title = 'Laser Live Control (laserLC) & Beam Modes',
		summary = 'Shape live laser fans, widths, rotations, horizon safety, and rays vs sheet.',
		steps = {
			{title = 'Create a "laserLC" Window', desc = 'Right-click empty grid -> "laserLC" -> draw and name your Laser Control panel.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Switch Rays, Sheet & Hybrid + QFX', desc = 'Adjust Size X/Y, Pos, Rot, Density, Beam Width, Horizon Safety, and toggle live QFX (Sweep, Rainbow, Strobe, Wipe, Jitter).', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'laser_presets_vlj', needs = {'lasers'}, num = 36, category = 'Lasers, Pyro & Visuals', level = 'Intermediate',
		title = '150 Laser Presets & VLJ Beat Auto-Sync',
		summary = 'Trigger 150 built-in laser shapes and auto-cycle them on the beat with VLJ.',
		steps = {
			{title = 'Browse 12 Laser Categories', desc = 'Inside your Laser Control / Effect setup, pick from 150 built-in presets (Fans, Tunnels, Beams, Geometric, Aerials).', dock = 'right', mode = 'explain'},
			{title = 'Enable VLJ Auto-Cycling', desc = 'Turn on VLJ in Laser Live Control and pick Beat Sync (e.g. every 8 beats) so laser cues morph automatically with the music!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'td_node_visuals', needs = {'visuals'}, num = 37, category = 'Lasers, Pyro & Visuals', level = 'Advanced',
		title = 'Node-Based Display Visuals (513-Op Graph)',
		summary = 'Build procedural 2D shaders, 3D SOP meshes, and POP particle clouds on LED walls!',
		steps = {
			{title = 'Create a "gif" (Visuals) Window', desc = 'Right-click empty grid -> "gif" -> draw and name your Display Visuals pool.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Open the Node Graph Patchbay', desc = 'Click "+" -> choose Node Graph (513-op visual, audio FFT & 3D patchbay) or a starter preset.', dock = 'right', mode = 'explain'},
			{title = 'Spawn, Wire & Preview Live', desc = 'Add TOP (2D), CHOP (LFO/Audio FFT), SOP (3D), or POP operators, wire green OUT -> blue IN, tweak sliders with live preview, and choose your Display Mapping mode!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'audio_songs_mixer', needs = {'audio'}, num = 38, category = 'Lasers, Pyro & Visuals', level = 'Beginner',
		title = 'Audio: Songs, Pitch/Speed & Speaker Mixer',
		summary = 'Play songs with live Pitch/Speed controls and route Main vs Subwoofer speakers.',
		steps = {
			{title = 'Create "songs", "audio" & "filter" Windows', desc = 'Right-click grid -> add "songs" (to load & pitch/speed tracks) and "audio" (for speaker group routing & EQ).', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Adjust Pitch & Speed', desc = 'When adding or editing a Song tile, adjust PlaybackSpeed and Pitch (semitones) to match slowed/sped-up Roblox audio cleanly!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'audio_spectrum_fft', num = 39, category = 'Lasers, Pyro & Visuals', level = 'Intermediate',
		title = 'Audio Spectrum (FFT) & Reactive Shows',
		summary = 'Monitor live Bass/Mid/High frequency energy and drive audio-reactive visuals.',
		steps = {
			{title = 'Create a "spectrum" Window', desc = 'Right-click empty grid -> "spectrum" -> draw your live FFT visualizer.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Play a Song & Watch FFT Bands', desc = 'Start any song in your Songs window! The Spectrum window displays real-time AudioAnalyzer frequency bars that also drive CHOP FFT visuals.', dock = 'bottom', mode = 'explain'},
		},
	},
	{
		id = 'pyro_fireworks', needs = {'pyro'}, num = 40, category = 'Lasers, Pyro & Visuals', level = 'Beginner',
		title = 'Pyro & OmegaFX Fireworks',
		summary = 'Fire CO2 jets, flame bursts, sparkulars, and multi-shot aerial fireworks.',
		steps = {
			{title = 'Create "pyro" & "firework" Windows', desc = 'Right-click grid -> add "pyro" and/or "firework" windows.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Pick Presets & Omega Sequences', desc = 'Click "+" to choose from 21 Pyro presets (CO2, Flame, Confetti, Wavo) or 14 Firework shapes + 9 OmegaFX firing sequences!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'hoists_trusses', num = 41, category = 'Lasers, Pyro & Visuals', level = 'Intermediate',
		title = 'Chain Hoists & Moving Trusses',
		summary = 'Raise, lower, tilt, and home motorized stage trusses safely from the server.',
		steps = {
			{title = 'Create a "hoist" Window (or Control -> Hoists)', desc = 'Right-click grid -> "hoist", or open Control -> Hoists.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Hold Raise / Lower / Home', desc = 'Select hoist groups, set movement speed, hold Raise or Lower to fly trusses smoothly, or click Home (Default) to return to trim height.', dock = 'right', mode = 'explain'},
		},
	},

	-- =========================================================================
	-- CATEGORY 8: CROWD, CAMS, KEYBINDS, SECURITY & DATA (42 - 45)
	-- =========================================================================
	{
		id = 'broadcast_cams', needs = {'cams'}, num = 42, category = 'Crowd, Broadcast & Security', level = 'Intermediate',
		title = 'Broadcast Cams & Camera Transitions',
		summary = 'Direct live camera cuts, smooth sweeps, FOV, shake, and Depth of Field.',
		steps = {
			{title = 'Create a "cams" Window', desc = 'Right-click empty grid -> "cams" -> draw and name your Broadcast Cams pool.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Create & Fire a Cam Cue', desc = 'Click "+" -> pick From/To Cam in Rig.cams, set Ease/Cut, FOV, Shake, Beat-FOV, or DOF, and click the cue to switch live broadcast views!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'crowd_drones', needs = {'crowd', 'drones'}, num = 43, category = 'Crowd, Broadcast & Security', level = 'Intermediate',
		title = 'Crowd Glowsticks & Festival Drone Swarms',
		summary = 'Sync audience glowstick tools and launch 3D aerial drone formations.',
		steps = {
			{title = 'Create "crowd" & "drones" Windows', desc = 'Right-click empty grid -> add "crowd" and/or "drones" windows.', dock = 'bottom', mode = 'right_click_grid'},
			{title = 'Sync Glowsticks & Morph Drones', desc = 'In Crowd, pick any of 11 glowstick effects or link Sweep L/H. In Drones, click Launch Grid and Morph into 3D shapes!', dock = 'right', mode = 'explain'},
		},
	},
	{
		id = 'keybinds_palettes', num = 44, category = 'Crowd, Broadcast & Security', level = 'Beginner',
		title = 'Keybinds & Keybind Palettes',
		summary = 'Bind keyboard keys to effects, playbacks, groups, blackout, and switch palettes.',
		steps = {
			{title = 'Right-Click Any Tile -> Keybind', desc = 'Right-click any Effect, Group, Playback, Cam, or top-bar button and pick "Keybind", then press any keyboard key!', dock = 'bottom', mode = 'explain'},
			{title = 'Manage Keybind Palettes', desc = 'Open Control -> "keybinds" (KP0) to view all bindings or create separate Keybind Palettes for different songs.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
		},
	},
	{
		id = 'management_showfiles_flux', num = 45, category = 'Crowd, Broadcast & Security', level = 'Advanced',
		title = 'Management, Roles, Showfiles & Flux Importer',
		summary = 'Set Discord-style roles & Rig.security walls, backup showfiles, and import Flux.',
		steps = {
			{title = 'Open Control -> Management', desc = 'Click Control -> "management" to configure Role ranks, Gamepass/Group VIP auto-assign, and Rig.security invisible barrier walls.', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
			{title = 'Open Control -> Show File (KP8)', desc = 'Click Control -> "show file" to Save to DataStore, enable Rolling 10-Version Auto-Save, Export/Import JSON, or import a legacy Flux showfile!', dock = 'bottom', mode = 'ref', ref = 'menuDropBtn'},
		},
	},
}

return lessons
