# Blur v1: Complete User Manual & Technical Encyclopedia

**Version:** `1.0.0`
**License:** GNU General Public License v3.0 (GPL-3.0)
**Copyright:** (C) 2026 Kinosaki (Kinosaki-1)
**Repository:** https://github.com/Kinosaki-1/Blur-V1

This manual is a complete, plain-English translation of the Blur v1 codebase (`91` exported Luau source files, `~63,000+` lines of code). It explains **how every feature actually works under the hood**, **how a human operates every window, button, slider, fader, and modal step by step**, **every single one of the 513 registered node operators**, and **full end-to-end worked show examples**.

---

## Table of Contents

1. [What Blur v1 Is & How Everything Connects](#1-what-blur-v1-is--how-everything-connects)
2. [Setup, `Settings.luau`, Whitelist & Roles](#2-setup-settingsluau-whitelist--roles)
3. [Stage Rigging & The `use/` Folder Contract](#3-stage-rigging--the-use-folder-contract)
4. [Console Boot, 16x8 Grid, Windows, Themes, Popups & 11 Languages](#4-console-boot-16x8-grid-windows-themes-popups--11-languages)
5. [Selecting Fixtures, Creating & Editing Groups & `Blurtricks`](#5-selecting-fixtures-creating--editing-groups--blurtricks)
6. [Encoders, Attributes, Locate, Blind, Park, Stomp, Freeze & Undo (`Oops`)](#6-encoders-attributes-locate-blind-park-stomp-freeze--undo-oops)
7. [The Exact 12-Tier Priority System (Why a Fixture Shows What It Shows)](#7-the-exact-12-tier-priority-system-why-a-fixture-shows-what-it-shows)
8. [Faders, Masters, Speedmasters, Playbacks, Cue Stacks & Recipes](#8-faders-masters-speedmasters-playbacks-cue-stacks--recipes)
9. [Creating Effects (Waveforms, Pixel Frames, 3D Cascading & Lasers)](#9-creating-effects-waveforms-pixel-frames-3d-cascading--lasers)
10. [Steps (ADSR Envelopes & Move In Black)](#10-steps-adsr-envelopes--move-in-black)
11. [Timecode Timeline & Live Show Recorder](#11-timecode-timeline--live-show-recorder)
12. [Visual Node Engine: How Nodes Work, How to Wire Them & Presets](#12-visual-node-engine-how-nodes-work-how-to-wire-them--presets)
13. [Audio Engine, Spatial Speakers & Audio-Reactive Lighting](#13-audio-engine-spatial-speakers--audio-reactive-lighting)
14. [Stage Hardware: Hoists, Pyro, Fireworks, OmegaFX, Drones, Cams & Crowd](#14-stage-hardware-hoists-pyro-fireworks-omegafx-drones-cams--crowd)
15. [Macros, Show Commands (`;`), Roles & `Rig.security` Barriers](#15-macros-show-commands--roles--rigsecurity-barriers)
16. [Showfiles, DataStore Limits, Flux Importer & ProTools](#16-showfiles-datastore-limits-flux-importer--protools)
17. [Worked End-to-End Live Show Recipes](#17-worked-end-to-end-live-show-recipes)
18. [Troubleshooting ("Why Is There No Output?")](#18-troubleshooting-why-is-there-no-output)
19. [Known Code Gaps & Release Notes (v1.0.0)](#19-known-code-gaps--release-notes-v100)
20. [Complete 513-Operator Node Encyclopedia (`TDEngine`)](#20-complete-513-operator-node-encyclopedia-tdengine)
21. [Complete 150 Built-in Laser Presets](#21-complete-150-built-in-laser-presets)
22. [Complete 91-File Source Code Inventory](#22-complete-91-file-source-code-inventory)

---

## 1. What Blur v1 Is & How Everything Connects

Blur v1 is a complete live show-control desk inside Roblox Studio. Instead of installing ten separate systems (lighting desk + laser switcher + GIF player + pyro trigger + firework launcher + hoist controller + drone swarm + camera switcher + crowd glowsticks + admin commands), Blur puts everything behind **one unified console**, **one shared showfile**, **one role system**, and **one BPM/Timecode clock**.

### 1.1 The Three-Layer Architecture

```text
+-----------------------------------------------------------------------+
| 1. PLAYER / OPERATOR CONSOLE (Client: AppMain.client.luau + Modules/) |
|    - Draws the 16x8 window grid (on 3D desk SurfaceGui or 2D Screen)  |
|    - Holds local programmer selections, open editors, UI language     |
|    - Runs smooth 60 FPS RenderStepped loops:                          |
|        * Effects.luau (math waves, pixel frames, lasers, 3D cascade)  |
|        * Steps.luau (ADSR step sequences + Move In Black)             |
|        * TDRuntime.luau (node graph -> EditableImage -> LED displays) |
|        * CamsEngine.luau (smooth camera damping + respawn restore)    |
|    - Computes final attribute value per fixture via 12-tier priority  |
+-----------------------------------+-----------------------------------+
                                    |
                          kitFolder.Net remotes
                                    |
+-----------------------------------v-----------------------------------+
| 2. SERVER AUTHORITY (Server: Bootstrap.server.luau + ServerHost.luau) |
|    - Checks whitelist / role permissions before honoring actions      |
|    - Saves & loads showfiles in DataStore with 4 MB & 50-char guards  |
|    - Keeps FIFO history snapshots & autosave timer                    |
|    - Steps hoist RopeConstraint physics on RunService.Heartbeat       |
|    - Executes server commands (;announce, ;kick, ;bring, ;tp, etc.)   |
|    - Replicates live state changes to every connected player          |
+-----------------------------------+-----------------------------------+
                                    |
+-----------------------------------v-----------------------------------+
| 3. PHYSICAL STAGE OUTPUT (Workspace.Blur.Stages.Main.Rig.*)           |
|    - main/      (moving profiles, washes, PARs, blinders, bars, etc.) |
|    - hoist/     (moving chain trusses)                                |
|    - pyro/      (emitter-driven flames, CO2, sparks, haze, confetti)  |
|    - fireworks/ (launchers + custom 3D shells + OmegaFX sequences)    |
|    - cams/      (hidden broadcast camera targets)                     |
|    - speakers/  (spatial Sound emitters + EQ role filters)            |
|    - drones/    (swarm units animated via formation coordinates)      |
|    - security/  (rank-gated collision & privacy barrier parts)        |
+-----------------------------------------------------------------------+
```

### 1.2 What Happens Every Millisecond When You Run Play

1. `Core/Bootstrap.server.luau` runs first on the server:
   - Sets `SoundService.DefaultListenerLocation = Enum.ListenerLocation.Character` so spatial speakers get louder as players walk toward the stage and quieter as they walk away.
   - If `workspace.StreamingEnabled` is turned on, it loops through every `Model` under `Stages.*.Rig` and sets `ModelStreamingMode = Enum.ModelStreamingMode.Persistent` so moving heads, lasers, and LED walls never unload from far away.
   - Hides every placeholder camera model inside `Rig.cams` (`Transparency = 1`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, disables Decals/Textures/Guis inside `Rig.cams`) so players never see floating camera boxes during a show.
   - Tags each stage folder (`BlurStage_1`, ...) and its `ConsoleApp` (`BlurApp_1`, ...), then starts `ServerHost.start(version, index)`.
2. `ServerHost.luau` loads the stage's `Settings.luau`, loads any saved showfile from `blur_v1_showfiles` (or falls back cleanly to `Core/DefaultShow.luau`), starts the `Heartbeat` hoist loop, and listens on `kitFolder.Net`.
3. On each client, `AppMain.client.luau` boots the `State`, `Fixtures`, `Effects`, `Steps`, `Timecode`, `AudioEngine`, `PyroEngine`, `DroneEngine`, `CamsEngine`, `CrowdEngine`, `MacrosEngine`, `TDRuntime`, `Reducer`, `SecurityAndCommands`, `Modals`, `Shell`, `Canvas`, and `Window` modules.
4. The 3D console panel starts as a plain black screen with bold `BLUR`, transitions through a rotating loading circle into a rounded welcome card showing your **Roblox headshot**, and waits for a click anywhere to reveal the full console workspace.

### 1.3 Why Every Player Can See the Same Show

When Operator A moves a fader, triggers an effect, drops a color preset, launches drones, changes BPM, or fires pyro:
- Client A updates locally immediately (so there is zero input lag for the operator).
- Client A sends the action through `shared.sendAction(...)` or `shared.sendAddonAction(...)` to `ServerHost.luau`.
- `ServerHost.luau` validates permissions, updates its authoritative state snapshot, and broadcasts the change to all connected clients (and late-joining players receive the current state snapshot when they connect).

---

## 2. Setup, `Settings.luau`, Whitelist & Roles

The **only** file you normally need to edit before pressing Play is:
`Workspace.Blur.Stages.Main.Config.Settings` (`src/Stages/Main/Config/Settings.luau`).

Keeping `Settings.luau` and `Rig` separate from `Core/` and `Runtime/` means you can update Blur's engine later without losing your patched fixtures, whitelist, or saved shows.

### 2.1 How Access Control Works (`AUTH_METHODS`)

`AUTH_METHODS` is a list of one or more rules checked together:

| Method | Who Gets Access | Configuration Used |
| :--- | :--- | :--- |
| `"public"` | Anyone who joins the server | None |
| `"users"` | Anyone listed in `ALLOWED_USERS` or `HARDCODED_ROLES` | `ALLOWED_USERS`, `HARDCODED_ROLES` |
| `"group"` | Anyone in your Roblox group at or above `GROUP_MIN_RANK` | `GROUP_ID`, `GROUP_MIN_RANK` (`0..255`) |
| `"gamepass"` | Anyone owning the Gamepass | `GAMEPASS_ID` |
| `"asset"` | Anyone owning the Roblox Asset/Shirt/Model | `ASSET_ID` |

You can combine multiple methods, for example `{ "users", "group" }`. The game/server owner **always** gets `"Full Control"` automatically even if they forget to list themselves.

### 2.2 Setting Up Operators & Permissions (`HARDCODED_ROLES`)

You can assign roles by **Username** or numeric **UserId** (UserIds are safer if someone renames their Roblox account):

- `"Full Control"` -> Everything enabled (lights, lasers, displays, pyro, fireworks, hoists, cams, clock, whitelist, layout, showfiles, record).
- `"Lighting Op"` -> Lights, Blackout, Layout, Record.
- `"Laser Op"` -> Lasers, Layout, Record.
- `"Display / VJ"` -> Displays / Visuals, Layout.
- `"Pyro Tech"` -> Pyro, Fireworks, Hoists, Layout.
- `"Broadcast / Director"` -> Cams, Layout.

Or write a custom permissions table directly:

```lua
["StageTechName"] = {
    role = "Custom Tech",
    fullControl = false,
    scopes = { lights = true, lasers = false, display = true, hoists = false, pyro = false, cams = true },
    can    = { manageWhitelist = false, changeClock = false, blackout = true, editLayout = true, showfile = false, record = false },
}
```

`KICK_ON_TAMPER = true` kicks players who try to bypass the UI and fire protected admin remotes directly without permission.

### 2.3 Output, Performance, Showfile & Appearance Settings

| Setting | Default | Plain-English Explanation |
| :--- | :--- | :--- |
| `Version` | `"1.0.0"` | Current Blur kit version string |
| `SHOW_NAME` | `"Show"` | DataStore key for this stage (automatically truncated to 50 chars) |
| `SHOW_AUTOSAVE` | `false` | When `true`, `ServerHost` periodically saves dirty showfiles automatically |
| `SHOW_EDITORS` | `{ ... }` | Users permitted to save, switch, import, or delete showfiles |
| `ENABLE_BEAMS` | `true` | Turns volumetric stage light beams on or off globally |
| `INDIVIDUAL_RAYCAST` | `false` | Per-fixture beam occlusion raycasts (more realistic around walls, heavier cost) |
| `ENABLE_REDUCER` | `true` | Automatic pixel `SpotLight` batching via `Reducer.luau` (also toggleable live in About) |
| `WALLPAPER_ASSET` | `""` | Optional `rbxassetid://` image shown behind console windows |
| `WALLPAPER_TRANSPARENCY` | `0.65` | `0` = fully opaque image, `1` = fully hidden |
| `START_DOCKED` | `false` | `false` = starts on 3D in-world panel, `true` = docks straight to 2D `ScreenGui` |
| `DEFAULT_LOCALE` | `"en"` | Default UI language on boot (each player can still switch their own language live) |

---

## 3. Stage Rigging & The `use/` Folder Contract

Blur auto-detects every fixture in `Workspace.Blur.Stages.Main.Rig` by matching folder names against `Core/FixtureSpecs.luau` and inspecting each numbered model's **`use/`** folder.

### 3.1 Why the `use/` Folder Makes Custom Models Easy

You can build or replace the visual 3D body of ANY fixture with anything you like (keep decorative meshes in a `model/` folder or outside `use/`). Blur **only** drives the controllable parts placed inside `use/`.

```text
Rig/main/<FixtureType>/1/
  model/                <- Decorative casing / meshes (Blur ignores these!)
  use/                  <- Everything Blur actually controls:
    lamp/               <- (PAR / Wash / Spot) Glowing lens Part
      light             <- SpotLight / PointLight / SurfaceLight
      beam              <- Beam / cone mesh
    lamps/              <- (Dual-mode Profile fixtures)
      beam/             <- Sharp beam lens + light + beam
      gobo/             <- Gobo projection lens + light + beams
    pan                 <- (or use/motors/pan) Motor/pivot Part rotated horizontally
    tilt                <- (or use/motors/tilt) Motor/pivot Part rotated vertically
    spin                <- (or use/motors/spin) Optional continuous rotation motor
    pixels/
      1/                <- Primary row of LED pixel Parts (each can have child 'light')
      2/                <- Secondary pixel row (used by tilting bars / JDC-style panels)
      3/                <- Optional third pixel layer
```

For **Pyro and Fireworks**, the contract is even simpler:

```text
Rig/pyro/<Category>/1/        (Categories: Co2, Flames, Sparks, Geyser, Haze, Confetti, Fan)
  model/                      <- Optional casing meshes (empty works fine!)
  use/
    emitter                   <- Single anchored Part holding ParticleEmitters + optional Sound

Rig/fireworks/<Category>/1/   (Categories: Cakes, Mortars, Fountains, Towers)
  model/                      <- Optional launcher casing meshes
  use/
    emitter                   <- Single anchored Part marking the launch point & angle
```

### 3.2 Complete Fixture Attributes & Ranges (`Core/FixtureSpecs.luau`)

- **Moving Profiles** (`profile`, `bad boy`, `mac viper profile`, `MAC_Viper_XIP_Roblox`, `Martin MAC Viper Profile`, `Maverick Silens 2X Profile`, `Maverick Storm 4 Profile`, `Ayrton Cobra`, `Robe MegaPointe`, `rush mh 7`, `sl-600`, `Profile Big asss `):
  - `dim`: `0..100` (controls light brightness, beam brightness `0.25`, gobo beam `0.025`, mode-aware)
  - `shutter`: `0..100` (`100` = Open, `0` = Closed)
  - `color`: RGB / HSV
  - `wheel`: `'beam'` or `'gobo'`
  - `iris`: `5..100` (default `100` = widest)
  - `gobo`: `0..15` (default `0` = Open)
  - `gobo spin`: `-100..100` (default `0` = stopped)
  - `zoom`: default `25` (maps light angle `2.2..45`, beam width `4.6..146.4`, gobo width `1.15..36.6`, gobo spread `3.5..54.9`)
  - `pan`: `-270..270` degrees
  - `tilt`: `-125..125` degrees
  - `spin`: `-inf..inf` (default `-90`)
- **Moving Washes** (`wash`, `mac aura xb`, `rush mh 6`, `Ilumipod_ML_Roblox`):
  - `dim`, `shutter`, `color`, `zoom` (default `50`, light angle `12..52`, beam width `15..80`), `pan` (`-270..270`), `tilt` (`-115..115`).
- **PARs** (`par`, `freedom par`, `z100`, `Par Classic`): `dim`, `shutter`, `color`.
- **Pixel Bars & Blinders** (`blinder`, `blinder 1/2/4/8`, `color force`, `color force 12/48`, `colorsun`, `line`, `line 2/4/8`, `patt`, `shocker 2/4`, `LED Line`, `Pixel Bar 3/4/6/8/10/12/16Cell`): whole-fixture `main` module plus individual `cell` module mapped to `use/pixels/1/*`.
- **Tilting Pixel Bars** (`tilt pixel`, `GLP_X4_Bar_20_Roblox`, `Beam Bar 8`): `main.tilt` motor plus `cell` module mapped to `use/pixels/2/*`.
- **Specialized Fixtures:** `atomic`, `jdc1`, `q7`, `magic blade`, `magic panel`, `follow spotlight`, `display`, `laser`, `hoist`, `pyro`, `fireworks`, `drones`, `speakers`, `Astera Helios`, `Beam Spot`.

### 3.3 How `Reducer.luau` Keeps Dense Pixel Rigs Smooth

Roblox limits how many real-time `SpotLight` shadows/lights render smoothly at once. When you place dozens of 16-cell LED bars or matrices, `Reducer.luau` (enabled by `ENABLE_REDUCER = true`) batches dirty pixel lights together automatically (`markLightDirty` / `markAllDirty`) instead of hammering the GPU every frame. You can check stats with `reducer.getStats()` or toggle it off live in the **About** window while diagnosing an individual pixel light.

---

## 4. Console Boot, 16x8 Grid, Windows, Themes, Popups & 11 Languages

### 4.1 Console Layout & Navigation (`Canvas.luau`, `Shell.luau`, `Window.luau`)

- The workspace is divided into **Tabs** (top dropdown pill) -> **Pages** -> **16 columns by 8 rows** of tile slots.
- Click **`+`** in an empty grid area to place any window type and drag its size on the 16x8 grid.
- **Top bar:** Shows `Blur V1`, centered Tab/Page switcher, user headshot badge (no placeholder letter), quick tool buttons, and docked/3D toggle.
- **Side rail:** Quick-access icons for Select Fixtures, Clear Selections, Encoders, Blackout, Clock, Keybinds, Whitelist, Show File, Gradient/Themes, Addons, Language, and About (`?`).
- **Truncation:** Whenever a Tab, Page, Window, or Slot name is longer than its button width, Blur truncates it cleanly with `...` and displays the full name on hover.

### 4.2 Every Window Type in `Window.luau`

| Window Kind | Pool / View Purpose |
| :--- | :--- |
| `group` | Saved fixture selection tiles (click to load selection, edit/merge via Group Editor) |
| `intensity` | Saved dimmer level presets (`0..100%`) |
| `color` | Saved RGB/HSV color presets |
| `spectrum` | Interactive color wheel / spectrum picker |
| `position` | Saved Pan/Tilt snapshot presets |
| `iris` | Saved Iris / Zoom presets |
| `gobo` | Built-in geometric gobos, custom Decal Asset ID gobos, and freehand drawn gobos |
| `texture` | Beam texture presets and custom uploaded beam textures |
| `blurtricks` / `matricks` | Selection order, interleave (`Odd`/`Even`), `Blocks`, `Wings`, shuffle seed, and spatial phase |
| `fixtureSheet` | Live readout table showing every selected fixture's winning value & priority badge (`PK`/`BLK`/`HLT`/`FLW`/`SUP`/`STM`/`FX`/`STP`/`PB`/`PRG`/`BASE`) |
| `follow` | Target/player follow override controls |
| `effect` | Multi-layer FX pool (math waves, pixel frame animations, 3D cascades, laser presets/frames) |
| `step` | Timed ADSR Step sequences with optional `MIB` |
| `fader` | Assignable vertical faders (Grand Master, Group Master, Type Master, Speedmaster, Playback, Temp, Audio) |
| `playback` | Stored cue/look tiles with priority tiers, fade times, and Flash (`FL`) buttons |
| `bpm` | Master BPM / Tap Tempo / Speedmaster controls |
| `clock` | Clock & time-of-day / timer controls |
| `timecode` | Multi-track timestamped timeline editor & Live Show Recorder |
| `macros` | Sequential 12-action macro tiles |
| `commands` | Quick command runner (`;blackout`, `;bpm 128`, `;cam ...`, `;announce ...`) |
| `laserPreset` | Browse & trigger all 150 built-in laser presets |
| `laserLC` | Live laser control modifiers (hue shift, width, spread, shutter, color mode) |
| `laserFrames` | 12-beam frame-by-frame laser sequence editor |
| `quickLaser` | Rapid 15-shape procedural laser generator (`circle`, `star5`, `liquidSky`, etc.) |
| `gif` | Spritesheet GIF & image texture player for displays |
| `pixelFrames` | Grid-based frame-by-frame pixel animator with Group Repeat |
| `cascade3d` | 3D world-space expanding ripple wave editor |
| `DisplayGroup` / `GifSource` / `ShapeDecal` / `Composite` / `Transform` / `Level` | Visual layer / projection controls |
| `songs` / `audio` / `filter` / `AudioAnalyze` / `AudioTrigger` | Song library, player, EQ mixer, speaker roles, and audio-reactive triggers |
| `hoist` | Chain hoist Raise / Lower / Stop / Home controls |
| `pyro` | Stage pyro triggers (Toggle, Hold, Pulse, Random) |
| `firework` | Custom 2D/3D drawable fireworks + 14 presets + 9 OmegaFX sequences |
| `drones` | Swarm Launch Grid / Morph / Return Home / Emergency Cut / Pyro Toggle |
| `cams` | Broadcast camera cue switcher & Watch mode |
| `crowd` | Audience glowstick `Tool` pattern, color, sweep, and ON/OFF controls |

### 4.3 Outside-Click Popup Dismissal (`Modals.luau`)

Transient menus, pickers, and popups mount a transparent `outsideCloseCatcher` button behind the popup with a **`0.08` second** same-frame guard:
- Left-clicking or right-clicking anywhere outside closes the popup cleanly.
- The click that *opened* the popup cannot accidentally dismiss it because of the `0.08s` check.
- Unsaved destructive confirmations and full canvas editors stay protected so you do not lose work by misclicking.

### 4.4 Per-Player Localization (`Locale.luau`)

Open the **Language** icon in the console to switch **your own client** live between all **11** languages (other operators on the server stay on their own chosen language):
`en` (English), `es` (Español), `ru` (Русский), `hi` (हिन्दी), `ro` (Română), `zh` (中文), `pt` (Português), `de` (Deutsch), `tr` (Türkçe), `id` (Bahasa Indonesia), `nl` (Nederlands).

---

## 5. Selecting Fixtures, Creating & Editing Groups & `Blurtricks`

### 5.1 Step-by-Step: Selecting Fixtures (`openFixtureSelectionWizard`)

1. Click the **Select Fixtures** icon in the side rail (or open a **Group** picker).
2. Choose a fixture type (for example `profile`, `wash`, `par`, `pixel bar`, `laser`, `display`, or `speakers`).
3. Choose the module (`main` for whole fixtures, or `cell` for individual LED pixels inside bars/matrices!).
4. Pick individual numbered units (`1`, `2`, `5`, ...) or toggle **All**.
5. Click **Accept**. Your active selection is stored in `shared.selections` and highlighted in the stage viewport.
   - To start fresh anytime, click **Clear Selections**.

### 5.2 Step-by-Step: How Groups Are Created, Edited & Used (`openGroupEditor`)

A **Group** is a reusable snapshot of `shared.selections` stored inside a `group` window slot.

1. First select the exact fixtures you want in the group (you can mix types, for example PARs + blinders together, or just `speakers`!).
2. Click an empty **`+`** tile inside a **`group`** window (or right-click an existing group tile to edit it).
3. The Group Editor modal (`editing the '<name>' group` or `new group`, `helpKey = 'groups'`) opens showing **every entry currently in `shared.selections`**, each with an inclusion toggle defaulting to **ON** (`included[i] = true`).
4. Uncheck any fixture entries you want to leave out of this group.
5. **Special Speaker Bonus:** If any selected item is `speakers` / `speaker`, the modal displays a **Speaker Role** selector (`full`, `sub`, `top`) that saves `slot.speakerRole` and configures the EQ filter automatically (Section 13).
6. Click **Accept**, type the group name (for example `Front Truss Profiles` or `All PARs`), and confirm.
7. **Using the Group later:**
   - Single-click the Group tile to load all its fixtures into `shared.selections`.
   - Bind Effects, Steps, Faders (Group Masters), Recipes, or Timecode clips directly to that Group tile so every member moves together.

### 5.3 How `Blurtricks` (`openMatricksEditor`) Transforms Selection Order

`Blurtricks` does not change your saved fixtures; it transforms **how your current selection is sliced and ordered** when you apply a preset, sweep, or effect (`engine.applyMatricksToUnits`):

| Control | What It Does | Example on 8 Fixtures `[1,2,3,4,5,6,7,8]` |
| :--- | :--- | :--- |
| `selection order` | `'normal'`, `'reverse'`, or `'shuffle'` (deterministic `Random.new(shuffleSeed or 1042)`) | `reverse` -> `[8,7,6,5,4,3,2,1]` |
| `interleave mask` | Picks alternating fixtures (e.g., `Odd` or `Even`) | `Odd` -> `[1,3,5,7]` |
| `blocks` | Groups adjacent fixtures so each block shares the same phase/value | `blocks = 2` -> `(1,2), (3,4), (5,6), (7,8)` |
| `wings` | Mirrors phase/values symmetrically from the center or edges (positive or negative mirror count, e.g., `2`, `-2`) | `wings = 2` -> `(1,8), (2,7), (3,6), (4,5)` |
| `spatial phase axis` | Distributes phase by **patch index** or real **3D stage position** (`X`, `Y`, `Z`, `Radial`) | Uses actual `getUnitPosition(u)` in studs |
| `fade sweep to` / `delay sweep to` | Ramps fade or delay timing smoothly across the transformed order | Creates instant cascading wipes |

---

## 6. Encoders, Attributes, Locate, Blind, Park, Stomp, Freeze & Undo (`Oops`)

### 6.1 Using the Encoders (`Encoders.luau`)

Open the **Encoders** drawer to tweak live attributes on everything currently selected in `shared.selections`:

- **Intensity / Shutter:** `dim` (`0..100%`), `shutter` (`0..100`, **`100` = Open**, `0` = Closed).
- **Color:** Hue / Saturation / Value or RGB sliders (plus Spectrum wheel).
- **Position:** `pan` (`-270..270`), `tilt` (`-125..125` on profiles, `-115..115` on washes), optional `Inv Pan` inversion.
- **Optics:** `zoom` (beam angle/spread), `iris` (`5..100%`), `wheel` (`beam` vs `gobo`), `gobo` (`0..15`), `gobo spin` (`-100..100`).
- **Fine mode:** Scales encoder drag sensitivity (e.g., `0.2`) for precision aiming.
- **`Def`:** Resets the touched attribute back to `engine.getDefaultAttrValue(attr)`.
- **`Locate`:** Instantly snaps selected fixtures to white, `dim = 100`, `shutter = 100`, upright position so you can verify they respond.

### 6.2 Live Console Override Modes

- **Blind (`setBlindMode`):** Lets you dial new colors, positions, and levels in the programmer *without* changing what the audience sees on stage until you store/release.
- **Freeze (`shared.freezeMode`):** Elevates your active programmer overrides *above* running Effects and Playbacks so you can grab a fixture live mid-song and hold it steady.
- **Park (`parkSelections` / `unparkSelections`):** Locks selected attributes at their exact current value above **everything** (even Blackout!). Always unpark fixtures after testing (`unparkSelections` or `clearAllOverrides`).
- **Stomp (`stompSelections` / `clearStomp`):** Stops an active Effect on *just* the selected fixtures/attributes without turning off the Effect for the rest of the rig.
- **Undo (`Oops`):** `shared.pushUndo`, `shared.undo()`, and `shared.undoToCommand()` reverse recent programmer changes cleanly.

---

## 7. The Exact 12-Tier Priority System (Why a Fixture Shows What It Shows)

Every time Blur evaluates what value a fixture should display for any attribute (`dim`, `pan`, `tilt`, `color`, `zoom`, `iris`, `gobo`, etc.), `Fixtures.luau:getEffectiveValueWithSource(unit, attrName)` runs this exact top-to-bottom check. The **first** rule that matches **wins** and stamps its badge in the Live Fixture Sheet:

| Tier | Badge | Source Label | Exact Condition in `Fixtures.luau` |
| :---: | :---: | :--- | :--- |
| 1 | `PK` | `Parked` | `unit.parked[attr] ~= nil` (beats Blackout and everything else) |
| 2 | `BLK` | `Blackout` | `shared.blackout == true` and `attr == 'dim'` -> outputs `0` |
| 3 | `HLT` | `Highlight` | `unit.highlightOn == true` and `attr == 'dim'` or `'shutter'` -> outputs `100` |
| 4 | `FLW` | `Follow` | `unit.followOverride[attr] ~= nil` |
| 5 | `SUP` | `Super PB` | `pbTier == 4` and `unit.pbVal[attr] ~= nil` (Super Playback beats Freeze, Stomp, and FX!) |
| 6 | `PRG` | `Freeze` / `Blind+Freeze` | `unit.progOverride[attr] == true` and `shared.freezeMode == true` |
| 7 | `STM` | `Stomped` | `unit.stompAttr[attr] == true` (beats running Effects!) |
| 8 | `FX` | `Effect` | `unit.fxAbs[attr] ~= nil` or `math.abs(unit.fxRel[attr]) > 0.001` |
| 9 | `PB` | `High PB` | `pbTier == 3` and `unit.pbVal[attr] ~= nil` (High Playback beats Steps!) |
| 10 | `STP` | `Step` | `unit.stepVal[attr] ~= nil` |
| 11 | `PB` | `Playback` | `pbTier > 0` and `unit.pbVal[attr] ~= nil` and `not hasProg` |
| 12 | `PRG` | `Programmer` / `Blind` | `unit.progOverride[attr] == true` |
| 13 | `BASE` | `Base` | Underlying stored base attribute value |

*(Note: `PK` through `BASE` is 13 return branches across 12 override tiers + base fallback.)*

---

## 8. Faders, Masters, Speedmasters, Playbacks, Cue Stacks & Recipes

### 8.1 Fader Modes (`Editors.openFaderEditor`)

Click `+` inside a **`fader`** window to assign a fader slot to any of these targets:

- **Grand Master:** Scales global fixture intensity across the entire stage.
- **Group Master:** Scales intensity (or chosen target attribute) of one saved **Group**.
- **Auto-Type Master:** Automatically controls all fixtures sharing a specific model & module (e.g., all `profile/main` or all `par/main`).
- **Speedmaster:** Controls the tempo multiplier of any Effect, Step, or chase linked to it. Supports **Tap Tempo**, **`x2`**, **`/2`**, **`1x`**, and **Pause/Resume** (`shared.getSpeedmasterEffectiveBpm`, `tapSpeedmaster`, `setSpeedmasterControl`).
- **Playback Fader:** Controls output level/crossfade of a stored Playback look or Cue Stack.
- **Temp Fader (`faderMode == 'temp'`):** Smoothly fades the stored attributes in as you raise the fader and releases them completely back to whatever was underneath when you pull the fader back to `0`.
- **Audio / Zone Gain:** Controls live audio playback/zone volume.

Every fader also has a visible numeric readout and can be bound to keyboard keys using `Keybinds.openFaderBindModal`.

### 8.2 Storing Playbacks (`openPlaybackStoreModal`)

1. Build your look in the programmer (select fixtures, set dim, color, pan/tilt, zoom, iris, gobo).
2. Click `+` on a **`playback`** tile to open the Store Modal.
3. Choose:
   - **Store Mode & Attribute Filter Mask** (store all attributes, or only color / only position / only intensity!).
   - **Playback Priority Tier:** `low` (`1`), `normal` (`2`), `high` (`3`, beats Steps), or `super` (`4`, beats Freeze & Effects!).
   - **Fade In (`inTime`)** and **Fade Out (`offTime`)** from `0.0` to `10.0` seconds.
4. Confirm! Blur calls `captureLiveLook()` and `releaseCapturedLookFromProgrammer()` so the Playback immediately owns the stage cleanly without getting stuck behind programmer overrides.
5. **Flash (`FL`) button:** Holding `FL` snaps the Playback on instantly; releasing restores its previous state.

### 8.3 Cue Stacks (`openCueStackModal`)

Turn any Playback into a multi-cue theatrical/concert list:
- **Navigation:** `Go+`, `Go-`, `Load`, `Goto`.
- **Tracking vs Cue Only:** Choose whether unchanged attributes carry forward from the previous cue (`Tracking`) or stay isolated (`Cue Only`).
- **Cue Trigger Modes:** Manual (`Go`), `Follow`, `Time` (wait seconds), or `Sound` (fires on live audio band trigger, protected by `cueSoundLastAt` cooldown).
- **Per-Cue CMD / Macro:** Fire any command or macro automatically when a cue triggers (example: `Macro:ChorusPyro` or `Speed:MoveSpd pause` or `Speed:MoveSpd x2`).

### 8.4 Dynamic Recipes (`openRecipeEditor`)

A **Recipe** links a **Group** + **Presets** (e.g., Color Preset + Position Preset) + **Blurtricks** without baking static numbers. Whenever you update the referenced Color Preset from blue to gold, **every Recipe Playback referencing it updates automatically!**

---

## 9. Creating Effects (Waveforms, Pixel Frames, 3D Cascading & Lasers)

Opening **`+`** inside an **`effect`** window gives you **4 distinct creation engines**, all driven by `Modules/Effects.luau` on `RenderStepped`:

### 9.1 Standard Multi-Layer Waveform Effects (`openEffectEditor`)

Every standard effect contains one or more **layers** (`effectData.layers`). Each layer controls **one attribute** on **one group** with its own complete modulation settings:

| Layer Control | What It Does |
| :--- | :--- |
| `group` / `groups` | Target saved Group tile(s) (or current selection) |
| `attribute` | Which attribute moves (`dim`, `pan`, `tilt`, `color`, `zoom`, `iris`, `gobo`, etc.) |
| `form` | Wave shape: `sine`, `cosine`, `ramp`, `ramp+`, `ramp-`, `square`, `pwm`, `triangle`, `bump`, `swing`, `flat+`, `flat-`, `phase 1`, `phase 2`, `phase 3`, `random`, or **`customGraph`** (hand-drawn Catmull-Rom bezier curve!) |
| `rangeFrom` -> `rangeTo` | Minimum and maximum attribute values the wave swings between (e.g., `dim 0 -> 100`, or `pan -35 -> +35`) |
| `bpm` / `bpmCustom` | Sync to Master BPM, a **Speedmaster**, custom numeric BPM, or **Audio band** (`sub`, `mid`, `peak`, `master`) |
| `direction` / `bounce` | Plays forward, reverse, or bounces back and forth |
| `phaseAxis` | Distributes phase by patch order or real 3D stage coordinates (`X`, `Y`, `Z`, `Radial`) |
| `phaseFrom` -> `phaseTo` | Spread angle across the group (e.g., `0 -> 360` makes a full smooth wave ring) |
| `blocks` / `wings` | Groups adjacent fixtures or mirrors symmetrically (same math as `Blurtricks`!) |
| `width` | Duty cycle / pulse width (narrow width = sharp chase dot; wide width = soft rolling wave) |
| `scale` | Master multiplier over the layer amplitude |
| `fade` | Smooth entry/exit fade time (`0.0..10.0s`) |
| `singleShot` | Plays one cycle and stops automatically |
| `revert` | Returns fixtures to their underlying value when stopped |

**How to stack layers:** Add Layer 1 on `pan` (`sine`, `-40..+40`, `phase 0..360`) + Layer 2 on `tilt` (`cosine`, `-20..+20`, `phase 0..360`) + Layer 3 on `dim` (`bump`, `10..100`, `width 0.3`). The heads immediately draw a smooth 3D circle sweep with a chasing bright dot!

### 9.2 Pixel Frame-by-Frame Effects (`PixelFrameEditor.luau`)

For LED pixel bars, blinders, and matrices (`kind = 'pixelFrames'`):
1. Select your pixel bar/matrix group and open **Pixel Frame Editor**.
2. Paint cell colors frame-by-frame across the timeline grid.
3. Configure **FPS**, **Loop**, and **Group Repeat** (repeats your pattern cleanly across multiple bars in a group).
4. Save into an Effect pool slot to trigger like any normal effect or drop onto a Timecode track!

### 9.3 3D Cascading Effects (`Cascade3DEngine.luau` + `Cascade3DEditor.luau`)

For jaw-dropping stadium ripples across **real 3D world space** (`kind = 'cascade3d'`):
1. `createDefaultDraft` automatically computes the geometric center `(cx, cy, cz)` of your lighting rig.
2. Pick an emitter **3D shape**: `sphere`, `box`, `cylinder`, `plane`, or `gradient`.
3. Choose `targetMode` (`'pixel'` or whole fixture) and `colorMode` (`'gradient'` or open block).
4. Every frame, `Cascade3DEngine` computes each fixture's real 3D distance (`shapeDistance`) from the emitter shell, samples the color/intensity ramp (`sampleRamp`), and writes the live output (`evalAtPoint`).
5. Scrub manually with a **Progress fader** or let it sweep automatically across the whole arena!

### 9.4 Laser Effects (`openLaserPresetPicker`, `openLaserFrameEditor`, `openQuickLaserEditor`)

1. **Built-in Library (150 presets):** Pick from 12 categories (`wave`, `chase`, `pattern`, `color`, `advanced`, `geometric`, `rhythm`, `theatrical`, `ambient`, `motion`, `transition`, `celebration`), listed in full in Section 21.
2. **12-Beam Frame Editor (`laserFrames`):** Edit frame-by-frame beam visibility, transparency, emission, width, hex color, pan, and tilt (with smooth interpolation from any 15-slot built-in preset!).
3. **QuickLaser (`quickLaser`):** Instant generator with **15 built-in shapes**: `circle`, `coneTunnel`, `doubleFan`, `fanWave`, `flatFan`, `hexagon`, `horizonSweep`, `liquidSky`, `pentagon`, `sineRibbon`, `spiral`, `square`, `star5`, `star6`, `triangle`, plus live modifier FX and solo/flash cue mode.
4. **Live Laser Control (`laserLC`):** Real-time hue shift, brightness, width, spread, shutter, and color mode overrides applied on top of running laser presets.

---

## 10. Steps (ADSR Envelopes & Move In Black)

`Modules/Steps.luau` runs timed one-shot or chained cue steps using a classic synthesizer **ADSR envelope**:

```text
Value
100% |          +---------+
     |         /           \
     |        /   Dwell     \
     |       /               \
  0% +------+                 +------> Time
      Wait   Attack         Decay  (Revert?)
```

1. Click `+` inside a **`step`** window (`openStepEditor`).
2. Add one or more entries, each with target group/selections, attribute values, **`wait`** (delay before start), **`attack`** (ramp-up seconds), **`dwell`** (hold seconds), **`decay`** (ramp-down seconds), and **`revert`** (release channel afterward vs. hold).
3. **Move In Black (`mibEnabled = true`):** When a future entry needs moving heads dimmed at `0%`, `Steps` pre-positions their Pan/Tilt/Optics in the dark so they open cleanly on target instead of visibly sweeping into place!
4. **Overlap Safety:** Each running Step tracks every touched `(unit, attr)` pair in `run.touched`. Stopping Step A never accidentally zeroes a fixture still being driven by Step B.

---

## 11. Timecode Timeline & Live Show Recorder

`Modules/Timecode.luau` plays synchronized multi-track shows locked to exact song timestamps:

1. Create a timeline slot inside a **`timecode`** window (enter timeline name + optional **Timecode Song ID**).
2. Add clips onto tracks by **clicking** palette items (Effects, Steps, Intensity, Iris, Gobo, Pyro, Fireworks, Commands, Cams, etc.).
3. Set each clip's `trigger time (seconds)` and duration.
4. Click **Play** (or **Pause**, **Stop**, **Seek**). Blur assigns every active clip a collision-free runtime key ``__tc:{tlKey}:{trackId}:{clipId}``.
5. When a clip finishes (or Stop is pressed), Blur cleanly resets its output:
   - `effect` -> `effectEngine.stop(rKey, false)`
   - `step` -> `stepEngine.stop(rKey, false)`
   - `intensity` -> `dim = 0`
   - `iris` -> `iris = 100`
   - `gobo` -> `gobo = 0`, `wheel = 0`, `gobo spin = 0`
   - `attr` -> releases/resets that attribute.

---

## 12. Visual Node Engine: How Nodes Work, How to Wire Them & Presets

Blur v1 ships a real, TouchDesigner-inspired **7-family procedural visual node engine** under `Modules/TDEngine/` (compiled with `--!native` Luau).

### 12.1 Understanding the 7 Node Families & Colors

| Family | Count | Data Flowing Through Wires | What You Use It For |
| :--- | :---: | :--- | :--- |
| **`TOP`** (Texture) | **114** | 2D RGBA pixel buffers (`width x height x 4` bytes) | Procedural gradients, noise, kaleidoscopes, blurs, glows, composites, color grading, and 3D software rendering (`TOP:render`) |
| **`CHOP`** (Channel) | **105** | Live numeric signals & sample arrays | Audio loudness/FFT DSP, LFOs, beat pulses, timers, sequencers, smoothing (`lag`), math scaling, and parameter modulation |
| **`SOP`** (Surface) | **107** | 3D mesh tables (`positions`, `uvs`, `triangles`) | Spheres, tori, boxes, tubes, superformulas, fractal L-systems, particle streams, and 3D mesh deformers |
| **`POP`** (Point) | **96** | 3D point clouds (`px, py, pz, r, g, b, scale`) | Glowing particle swarms, depth-displaced textures (`POP:topto`), vortices, and force fields |
| **`DAT`** (Data) | **43** | Structured tables & text strings | Data lists, coordinate tables, CSV/JSON parsing, filtering, and routing into `SOP:datto`/`POP:datto` |
| **`MAT`** (Material) | **13** | Shading descriptor tables | Wireframe, constant, PBR, and surface styling attached to `COMP:geometry` input 2 |
| **`COMP`** (Component) | **35** | Hierarchy, cameras, lights, clocks, projection maps | Sub-networks, 3D cameras, lights, `COMP:time`, and **`COMP:projectionmapper`** (maps visuals onto LED walls!) |
| **Total** | **513** | | **Every single one of these 513 operators is documented in Section 20** |

### 12.2 Node Graph Editor Controls (`NodeGraph.luau`)

- **Spawn a node:** Click a family button (`COMP`, `TOP`, `CHOP`, `SOP`, `POP`, `DAT`, `MAT`), type to filter all operators in that family, and click a tile to spawn it.
- **Move a node:** Drag its header bar.
- **Pan the canvas:** Hold middle-mouse (scroll wheel) and drag.
- **Wire two nodes:** Click the **`OUT`** dot on the left node, then click the **`IN`** dot on the right node. (Circular feedback loops are automatically blocked by `Cycle(fromId, toId)` in `TDRuntime.luau` so the graph can never freeze Studio!)
- **Edit a parameter / slider:** Select the node and change any parameter (`key=value`, e.g., `brightness=1.4` or `axis=x`).
- **Bind a `CHOP` to ANY slider:** `op:bindPar(key, chopOp, channelName, scale, offset)` computes:
  `finalValue = chopValue * scale + offset`
  every single frame!
- **Bypass / Lock:** Toggle `bypass` to pass Input 1 straight through without running this node, or `lock` to freeze its output buffer.
- **Remove / Clear:** Right-click a node to remove it, or click **Clear Wires** to start fresh.

### 12.3 The 6 One-Click Starter Node Presets (`TDPalettePresets.luau`)

| Preset ID | Display Name | Nodes | What It Produces |
| :--- | :--- | :---: | :--- |
| `audioFeedbackTunnel` | `Feedback Tunnel` | 8 | Audio-reactive tunnel visual |
| `liquidNeonKaleidoscope` | `Liquid Kaleidoscope` | 6 | Mirrored flowing neon kaleidoscope |
| `rgbDelayPlasma` | `RGB Delay Plasma` | 5 | RGB channel-delayed plasma wave |
| `audioSpectrumWall` | `FFT Spectrum Wall` | 5 | Live audio FFT spectrum bars across LED walls |
| `superFormula3D` | `3D Holo Torus` | 6 | Spinning 3D superformula mesh rendered onto displays |
| `pointCloudVortex` | `PointCloud Vortex` | 6 | Spinning 3D particle vortex |

### 12.4 How Display Projection Mapping Works (`COMP:projectionmapper`)

One single `EditableImage` can drive flat, angled, curved, overhead, or split LED screens under `Rig.main.display`. `projectionmapper` inspects each panel's `SurfaceGui.Face` (`Front`, `Back`, `Left`, `Right`, `Top`, `Bottom`), clusters panels facing the same direction (`Dot > 0.88`), and slices `(u0,v0,u1,v1)`:

- **`stageUnfold`** *(default)*: Unfolds angled wings + center LED wall into one continuous panoramic canvas.
- **`spatialSlice`**: Crops UVs purely from real 3D world positions.
- **`cylindrical`**: Wraps smoothly around curved/arc LED walls.
- **`perWall`**: Repeats the full image cleanly across each separate wall cluster.
- **`fitEach`**: Fits the full `0..1` image onto every single panel individually.

### 12.5 Frame Baking & Zero-Lag Caching (`TDRuntime.luau`)

Complex node patches can bake **60 frames** (**36** on touch/low-spec devices) compressed with **Zstd + Base64** via `EncodingService` into either `blur_v1_tdcache` DataStore (`saveTDCache`/`loadTDCache`) or an optional static `TDBakedCache` / `BlurTDBakedCache` folder inside the place.

---

## 13. Audio Engine, Spatial Speakers & Audio-Reactive Lighting

`Modules/AudioEngine.luau` drives music playback, spatial speakers, EQ, and audio reactivity:

- **Songs vs. Song Player:** `Songs` stores your saved track library (Audio Asset IDs); `Song Player` plays, pauses, seeks (`seekTo`), steps (`stepSong`), and shifts speed/pitch (`setSpeedPitch`).
- **Base Player Volume:** `PLAYER_BASE_VOL = 0.25`.
- **Spatial Speaker Roles (`ROLE_EQ`):** Group your `Rig.speakers` models and tag each group's role right inside the Group Editor:
  - **`full`** (Mains / Line Arrays): Low `0 dB`, Mid `0 dB`, High `0 dB`
  - **`sub`** (Subwoofers): Low `+2 dB`, Mid `-80 dB`, High `-80 dB`
  - **`top`** (Mid/High Fills): Low `-6 dB`, Mid `0 dB`, High `0 dB`
- **Live Reactivity:** `audioEngine.getMeters()` feeds live loudness/bands into Effects (`sub`, `mid`, `peak`, `master`), `CHOPAudioDSP` visual nodes, and Cue Stack Sound triggers.

*(Remember: Roblox only plays audio IDs owned by the game/creator or marked public. Private audio IDs fail with `Requester does not have permission for Asset` in Output.)*

---

## 14. Stage Hardware: Hoists, Pyro, Fireworks, OmegaFX, Drones, Cams & Crowd

### 14.1 Chain Hoists (`ServerHost.luau`, `Fixtures.luau`)

- Operated smoothly on the server `Heartbeat` loop (`raise`, `lower`, `stop`, and `Home` via `state.hoistHoming`).
- Adjusts `RopeConstraint.Length` using `dir * speed * dt * 0.1` and syncs offsets back to clients (`syncHoistOffsetFromServer` / `flushHoistOffsets`) so attached fixtures track truss height live.

### 14.2 Stage Pyro (`Core/PyroCatalog.luau`, `Modules/PyroEngine.luau`)

Triggers individual stage pyro units under `Rig.pyro/<Category>/<Unit>/use/emitter` with **Toggle**, **Hold**, **Pulse**, or **Random** modes. All **21** presets are tintable:

- **Flames (4):** `wavo_fire`, `wavo_tall_flame`, `wavo_flame_bar`, `bulb_fire` (one-shot)
- **Cryo & Atmosphere (6):** `wavo_co2`, `wavo_eco2_jet`, `wavo_geyser`, `wavo_haze`, `wavo_fog`, `bubbles`
- **Sparks & Confetti (5):** `cold_spark`, `stage_sparks`, `confetti` (one-shot), `streamers` (one-shot), `powder` (one-shot)
- **Mines & Comets (6):** `cone_mine`, `crackle_mine`, `spark_comet`, `big_boy_mine`, `spark_lines`, `fw_line`.

### 14.3 Fireworks & OmegaFX (`Core/PyroCatalog.luau`, `Core/OmegaFX/`)

- **14 Built-in Firework Presets:** `big_shell`, `small_shell`, `drop_shell`, `dot_shell`, `bomb_shell`, `gold_willow`, `blue_peony`, `crimson_chry`, `saturn_ring` (`double_ring`), `heart_burst` (`heart`), `star_burst` (`star`), `spiral_gal` (`spiral`), `palm_tree` (`palm`), `rainbow_fin` (`rainbow` + `crackle`).
- **Custom Drawable Firework (`openFireworkSlotPicker`):** Draw any freehand shape or stamp, customize launch altitude, burst spread, star count, gravity/droop, fan angles (`start`/`end`), from/to launcher pads, shot interval, and shell count!
- **9 OmegaFX Sequences:** `0 Left to Right`, `1 Right to Left`, `2 Outwards In`, `3 Shifted Out-In`, `4 Center Out`, `5 Shifted Center-Out`, `6 Odd First`, `7 Even First`, `8 Random`. Dynamically discovers Aerial, Comet, and Mine modules inside `Core/OmegaFX/Effects`.

### 14.4 Festival Drones (`Modules/DroneEngine.luau`, `Rig/drones/Positions.luau`)

API: `launchGrid`, `morphTo(formation)`, `returnHome`, `emergencyCut`, `setPyro`, `getFormationNames`, `getState`. Uses precomputed 3D formation coordinates stored in `Positions.luau` (3,866 lines).

### 14.5 Broadcast Cams (`Modules/CamsEngine.luau`)

API: `getCameraList`, `getFocusPoints`, `findCamByName`, `setWatching`, `triggerCue`, `applyPatch`, `getCurrentCFrame`, `getState`. Smoothly eases `CurrentCamera` between cues with custom FOV and automatically restores normal player camera control on `Esc`, exiting Watch, or avatar respawn (`CharacterAdded`).

### 14.6 Crowd Glowsticks (`Modules/CrowdEngine.luau`)

Equippable `Tool` (`CanBeDropped = false`) placed inside player `Backpack` and synced across all clients. Supports **11** built-in effects/sweeps: `solid`, `sine`, `hold`, `sweep_td`, `sweep_dt`, `sweep_rl`, `sweep_lr`, `sweep_bl_tr`, `sweep_tr_bl`, `sweep_tl_br`, `sweep_br_tl`.

---

## 15. Macros, Show Commands (`;`), Roles & `Rig.security` Barriers

### 15.1 Macros (`Modules/MacrosEngine.luau`)

Chain up to any number of the **12 action kinds** in sequence and trigger from a tile, keybind, `;macro <name>`, or Timecode cue:

| Action Kind | Example | What It Does |
| :--- | :--- | :--- |
| `wait` | `1.0s` or `2b` | Pauses in seconds (`s`) or live BPM beats (`b`), clamped `0.02..60s` |
| `blackout` | `on` / `off` / `toggle` | Sets or toggles Blackout globally |
| `attr` | `dim=100` | Sets attribute on current selection |
| `color` | `255,255,255` | Applies RGB color to current selection |
| `sweep` | `L:255,60,120` | Updates Sweep L or Sweep H color |
| `slot` | `Effects/Wave 1` | Triggers any pool slot by `Window/Slot` or name |
| `pyro` | `wavo_co2` | Pulses a pyro preset |
| `firework` | `star` | Launches a firework shape or Omega shell |
| `song` | `110636313131368` | Starts playback of an audio ID |
| `cam` | `Cam_1_Front` | Cuts camera to target name |
| `drone` | `morph:sphere` | Sends `launch`, `rth`, or `morph:<formation>` |
| `command` | `;announce SHOWTIME` | Runs any show command |

### 15.2 Show Commands (`SecurityAndCommands.luau`, `ServerHost.luau`)

Use **`;`** in chat or Command Palette (`F2` / `~`). Legacy `:` still works too.

- **Client Commands:** `;fly` / `;unfly` (speed `55`, `WASD` + `E`/`Space`/`Q`), `;noclip` / `;clip`, `;blackout`, `;bpm <20..300>`, `;cam <name>`, `;macro <name>`.
- **Server Commands:** `;announce <text>` / `;h <text>` (`4.5s` top banner), `;kick <player>` (cannot kick self), `;bring <player>`, `;tp <player>` / `;to <player>`, `;respawn [player]` / `;re [player]`, `;god [player]`, `;speed <4..120>`.
- **Note:** `;lockserver` / `;unlockserver` are forwarded by the client module, but `ServerHost.luau` does not currently have handlers for them.

### 15.3 Default Roles & `Rig.security` Walls

Default rank ladder: `Owner` (`100`, `[OWNER]`) > `Admin` (`80`, `[ADMIN]`) > `Lighting Op` (`60`, `[OP]`) > `VIP` (`30`, `[VIP]`) > `Guest` (`0`).

Any `BasePart` placed inside `Rig.security` (or `Workspace.Security`) becomes an automatic rank-gated barrier: players below `minRank` (default `30`) hit `CanCollide = true` (and `LocalTransparencyModifier = 0` when `opaque = true`), while authorized players pass straight through with `CanCollide = false` and `LocalTransparencyModifier = 1`.

---

## 16. Showfiles, DataStore Limits, Flux Importer & ProTools

### 16.1 Persistence & Automatic Safety Guards (`ServerHost.luau`)

- **DataStores:** `blur_v1_showfiles` (scope `'showfiles'`), `blur_v1_showfiles_legacy`, `blur_v1_tdcache`, and `flux kit`.
- **Key Guard:** Automatically clamps showfile keys to **50 characters** (`:sub(1, 50)`).
- **4 MB Guard:** Before `SetAsync`, trims oldest `payload.history` entries until JSON size `< 3,200,000` bytes; if still `> 4,194,304`, clears `history`; if still `> 4,194,304`, logs a clear warning and returns `false` instead of silently failing.
- **Studio Note:** Enable **Game Settings > Security > Enable Studio Access to API Services** to persist across Studio Play sessions.

### 16.2 Flux-to-Blur Importer (`Modules/FluxImporter.luau`)

Scans existing Flux kits/show data in the place (`findFluxRoot`, `scan`, `runImport`, `openImportModal`) so you can bring Flux rigs, groups, and compatible presets straight into Blur v1.

### 16.3 Built-in ProTools (`Modules/ProTools.luau`)

- **`openAtmosphereModal`:** Lighting mood presets (`Dark Warehouse`, `Golden Sunset`, `Daylight Festival`) with startup baseline snapshot and **`Restore Original Lighting`**.
- **`openPatchSheet`:** Quick overview table of patched rig fixtures.
- **`openAimModal` / `aimSelectionsAtPoint`:** Aim every selected moving head at one 3D stage coordinate.
- **`autoBuildStarterShow`:** Builds a starter console layout fast on a blank stage.
- **`openScreenLockModal`:** Protects the console from accidental clicks mid-show.
- **`openCommandPalette`:** Fast keyboard command launcher (`F2` / `~`).
- **`mountPerfHud`:** Live FPS / performance overlay.
- **`openStudioAiBuilder`:** Studio-only pre-show builder helper.

---

## 17. Worked End-to-End Live Show Recipes

### Recipe A: Building a Full Song Drop from Zero

1. **Patch & Group:** Select all profiles -> save Group **`All Profiles`**. Select all PARs -> save Group **`All PARs`**. Group `Rig.speakers` as **`Main Arrays`** (`role = full`) and **`Subs`** (`role = sub`).
2. **Buildup Look (Playback 1):** Select `All Profiles` -> `Locate` -> Color cyan (`0,200,255`) -> Zoom `15` -> Fan Pan/Tilt inward -> Store into **Playback 1** (`Buildup`, fade `2.0s`, priority `normal`).
3. **Moving Effect:** Open `effect` -> `+` -> Standard Effect -> Target `All Profiles` -> Layer 1: `pan`, `sine`, `-35..35`, `phase 0..360`, BPM sync -> Layer 2: `tilt`, `cosine`, `-15..15`, `phase 0..360` -> Layer 3: `dim`, `bump`, `20..100`, `width 0.35`.
4. **Drop Blinder Step:** Open `step` -> `+` -> Target `All PARs` -> `dim=100`, white, `wait=0`, `attack=0.04`, `dwell=0.25`, `decay=0.9`, `revert=yes`.
5. **Audio-Reactive Visual Wall:** Open Node Graph -> load preset `FFT Spectrum Wall` -> wire into `COMP:projectionmapper` (`stageUnfold`) -> play your track.
6. **One-Click Drop Macro:** Add `cam:Cam_1_Front` -> `slot:Steps/Drop Blinder` -> `pyro:wavo_co2` -> `color:255,40,180` -> `command:;announce DROP!`.
7. **Bind or Timecode:** Bind the macro to a keyboard key via **Keybinds**, or click-add it onto a **Timecode** track at the drop second.

### Recipe B: Custom Audio-Reactive 3D Hologram Node Patch

1. Spawn `CHOP:audio` (or `CHOP:audiospectrum`) -> `CHOP:math` -> `CHOP:lag` (smooth decay so motion feels buttery).
2. Spawn `SOP:superquad` (set `m1=6`, `m2=6`) -> `SOP:noise` (gentle vertex ripple).
3. Bind `SOP:noise` amplitude parameter to the smoothed `CHOP:lag` output via `bindPar`.
4. Spawn `TOP:render` (`style = 'shadedWire'`, `rotSpeedY = 28`), connect the `SOP` mesh into Input 1.
5. Pass `TOP:render` -> `TOP:hsvadjust` -> `TOP:bloom` -> `COMP:projectionmapper` (`cylindrical` for curved LED walls or `stageUnfold` for flat + side wings).

### Recipe C: Festival Opener with Hoists, Drones, Fireworks & Crowd

1. Lower truss group slightly in **Hoist** (`Lower` -> check `Home`).
2. In **Drones**, click **Launch Grid**, morph between formations (`morphTo`), keep **Return Home** and **Emergency Cut** handy.
3. In **Fireworks**, pick Omega sequence **`4 Center Out`**, fire a chorus barrage.
4. Set **Crowd** glowsticks to `sweep_lr` (cyan/white) to sweep the whole audience left-to-right.
5. Finish with `;blackout`, click **Restore Original Lighting**, and press **Save**.

---

## 18. Troubleshooting ("Why Is There No Output?")

| Symptom | Fast Check | Fix |
| :--- | :--- | :--- |
| Fixture stuck dark or won't move | Open **Live Fixture Sheet** | Check badge: `PK` (Unpark), `BLK` (`;blackout`), `STM` (Clear Stomp), `SUP` (Super PB owning it) |
| Dim is `100` but beam stays off | Check `shutter` encoder | Set `shutter = 100` (Open) |
| Dense pixel bar looks unlit | Check `Reducer` in **About** | Toggle Reducer off briefly to inspect direct `SpotLight`s |
| No music playing | Check Studio **Output** | Look for `Requester does not have permission for Asset` (use owned/public Audio ID) |
| Mesh invisible for other players | Check **Asset Privacy** | Owner must set uploaded meshes to **Open Use** in Studio Asset Manager |
| Showfile doesn't persist in Studio | Check Game Settings | Enable **Studio Access to API Services** and keep key `<= 50` chars, payload `< 4 MB` |
| Camera stuck after Watch | Press `Esc` or reset avatar | `CamsEngine` listens to `CharacterAdded` and restores `CurrentCamera` |

---

## 19. Known Code Gaps & Release Notes (v1.0.0)

1. `;lockserver` / `;unlockserver` are forwarded by `SecurityAndCommands.luau` but not yet implemented in `ServerHost.luau`.
2. `Fixtures.luau` laser raycasts do not yet explicitly exclude `Rig.security` barrier parts.
3. `Settings.luau` Luau type alias `LocaleCode` lists 5 codes, while `Locale.luau` supports 11.
4. `COMP:projectionmapper` ships with 5 modes (`stageUnfold`, `spatialSlice`, `cylindrical`, `perWall`, `fitEach`).
5. Binary Roblox instances (3D models, textures, and the 136 tiny `Core/OmegaFX/Effects` preset modules) remain in the distributed Roblox model rather than this git repo.
6. Third-party Restricted meshes/audio require their original owners to mark them **Open Use** for other creators to load them.

---

## 20. Complete 513-Operator Node Encyclopedia (`TDEngine`)

Every single registered operator across all 7 families (`COMP` 35, `TOP` 114, `CHOP` 105, `SOP` 107, `POP` 96, `DAT` 43, `MAT` 13 = **513 total**), extracted directly from the Luau source modules with plain-English purpose, inputs, parameters/clamped ranges, source file, and connection guidance.

### COMP Family (35 Registered Operators)

- **Role:** Scene containers, virtual cameras, stage lights, clocks, and LED projection mapping
- **Typical Input:** Optional upstream COMP/TOP/SOP/MAT/CHOP inputs depending on operator
- **Output Type:** Component / Scene / Projection UV Slice Table

#### `COMP:actor`
- **What it does:** Component Operator (**a ct or**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:ambientlight`
- **What it does:** Defines constant non-directional fill lighting so shadowed sides of 3D meshes remain subtly visible.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `color` = `{0.2`; `brightness` = `1`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:animation`
- **What it does:** Component Operator (**a ni ma ti on**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:annotate`
- **What it does:** Component Operator (**a nn ot at e**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:base`
- **What it does:** Container node that encapsulates a sub-network and exposes one selected output slot (outputSlot) back to the parent graph. Useful for grouping reusable visual modules into one tidy block.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `subNetwork` = `nil`; `outputSlot` = `'out1'`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:blend`
- **What it does:** Component Operator (**b le nd**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:bone`
- **What it does:** Component Operator (**b on e**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:bulletsolver`
- **What it does:** Component Operator (**b ul le ts ol ve r**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:button`
- **What it does:** Component Operator (**b ut to n**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:camera`
- **What it does:** Defines a virtual 3D camera placed at (tx,ty,tz) looking at (lookX,lookY,lookZ) with configurable field of view (ov, clamped 10 to 120 degrees). Drives perspective for TOP:render.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `tx` = `0`; `ty` = `10`; `tz` = `30`; `lookX` = `0`; `lookY` = `8`; `lookZ` = `0`; `fov` = `55` (clamped `10..120`)
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:camerablend`
- **What it does:** Smoothly interpolates position, orientation (CFrame:Lerp), and FOV between two COMP:camera nodes using lend (0.0 = Camera A, 1.0 = Camera B).
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `blend` = `0.5` (clamped `0..1`)
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:constraint`
- **What it does:** Component Operator (**c on st ra in t**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:container`
- **What it does:** Component Operator (**c on ta in er**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:environmentlight`
- **What it does:** Defines global environment light tint and intensity for 3D rendering passes.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `color` = `{1`; `brightness` = `1`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:field`
- **What it does:** Component Operator (**f ie ld**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:flowEmitter`
- **What it does:** Component Operator (**f lo wE mi tt er**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:force`
- **What it does:** Component Operator (**f or ce**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:geometry`
- **What it does:** Combines a 3D mesh (SOP input 1) and an optional material (MAT input 2) with full 3D position, rotation, and scale transforms (	x,ty,tz, x,ry,rz, sx,sy,sz) for rendering through TOP:render.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `tx` = `0`; `ty` = `8`; `tz` = `0`; `rx` = `0`; `ry` = `0`; `rz` = `0`; `sx` = `1`; `sy` = `1`; `sz` = `1`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:geotext`
- **What it does:** Component Operator (**g eo te xt**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:glsl`
- **What it does:** Component Operator (**g ls l**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:handle`
- **What it does:** Component Operator (**h an dl e**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:impulseforce`
- **What it does:** Component Operator (**i mp ul se fo rc e**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:light`
- **What it does:** Defines a virtual scene light (spot, point, or directional) with RGB color, brightness, range, and cone angle for shading 3D meshes in TOP:render.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `type` = `'spot'`; `color` = `{1`; `brightness` = `4`; `range` = `60`; `angle` = `45`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:list`
- **What it does:** Component Operator (**l is t**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:null`
- **What it does:** Component Operator (**n ul l**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:opviewer`
- **What it does:** Component Operator (**o pv ie we r**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:parameter`
- **What it does:** Component Operator (**p ar am et er**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:projectionmapper`
- **What it does:** Maps one visual EditableImage across multiple physical Roblox LED panels under Rig.main.display. Reads each panel's SurfaceGui.Face axes, clusters coplanar walls (Dot > 0.88), and outputs exact (u0,v0,u1,v1) crop slices in 5 modes: stageUnfold, spatialSlice, cylindrical, perWall, and itEach.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `displays` = `{}`; `mode` = `'stageUnfold'`
- **How to connect:** Wire final `TOP` visual IN -> select target panels from `Rig.main.display` -> choose one of the 5 mapping modes.

#### `COMP:replicator`
- **What it does:** Component Operator (**r ep li ca to r**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:select`
- **What it does:** Component Operator (**s el ec t**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:slider`
- **What it does:** Component Operator (**s li de r**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:table`
- **What it does:** Component Operator (**t ab le**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:text`
- **What it does:** Component Operator (**t ex t**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:time`
- **What it does:** Standalone transport clock emitting elapsed seconds, clamped pm (20 to 300), continuous eat, and fractional eatFrac (0..1).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Parameters / sliders:** `reset` = `false`; `play` = `true`; `bpm` = `120` (clamped `20..300`)
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

#### `COMP:widget`
- **What it does:** Component Operator (**w id ge t**) coordinating scene hierarchy, transforms, or stage projection.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau`
- **Default parameters:** `value = 0`
- **How to connect:** Combine with `TOP:render`, `SOP` meshes, or sub-networks inside the node canvas.

### TOP Family (114 Registered Operators)

- **Role:** 2D procedural generators, color grading, blurs, distortions, composites, and 3D renderers
- **Typical Input:** 0 to 2+ RGBA Texture buffers (EditableImage-compatible pixel buffers)
- **Output Type:** RGBA Texture buffer (width x height x 4 bytes)

#### `TOP:add`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:analyze`
- **What it does:** Per-pixel color grading and palette operator (**a na ly ze**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `operation` = `'average'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:antialias`
- **What it does:** Spatial image filter (**a nt ia li as**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:bloom`
- **What it does:** Spatial image filter (**b lo om**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `threshold` = `0.45`; `inputLevel` = `1`; `bloomIntensity` = `0.85`; `glowIntensity` = `0.25`; `glowColor` = `{1`; `radius` = `3`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:blur`
- **What it does:** Spatial image filter (**b lu r**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `size` = `3`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:cache`
- **What it does:** Spatial image filter (**c ac he**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `cacheSize` = `16` (clamped `2..60`); `outputIndex` = `0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:cacheselect`
- **What it does:** Spatial image filter (**c ac he se le ct**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `cacheOp` = `nil`; `index` = `4`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:cartesiantopolar`
- **What it does:** Stylized stage-visual effect filter (**c ar te si an to po la r**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `mode = 'cartesianToPolar'`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:changecolor`
- **What it does:** Stylized stage-visual effect filter (**c ha ng ec ol or**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `fromColor` = `{1`; `toColor` = `{0`; `tolerance` = `0.25`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:changetocolor`
- **What it does:** Stylized stage-visual effect filter (**c ha ng et oc ol or**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `fromColor={1,0,0},toColor={0,1,1},tolerance=0.25`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:channelmix`
- **What it does:** Per-pixel color grading and palette operator (**c ha nn el mi x**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `rr` = `1`; `rg` = `0`; `rb` = `0`; `gr` = `0`; `gg` = `1`; `gb` = `0`; `br` = `0`; `bg` = `0`; `bb` = `1`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:checker`
- **What it does:** Procedural 2D texture generator (**c he ck er**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `cols` = `8`; `rows` = `8`; `colorA` = `{1`; `colorB` = `{0`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:chopto`
- **What it does:** Procedural 2D texture generator (**c ho pt o**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `gain` = `1.0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:chromakey`
- **What it does:** Per-pixel color grading and palette operator (**c hr om ak ey**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `keyHue` = `0.33`; `hueRange` = `0.12`; `minSat` = `0.25`; `minVal` = `0.2`; `softness` = `0.08`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:circle`
- **What it does:** Procedural 2D texture generator (**c ir cl e**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `cx` = `0.5`; `cy` = `0.5`; `rx` = `0.3`; `ry` = `0.3`; `softness` = `0.03`; `borderWidth` = `0`; `fillColor` = `{1`; `bgColor` = `{0`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:colorthreshold`
- **What it does:** Stylized stage-visual effect filter (**c ol or th re sh ol d**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `threshold=0.5,softness=0.05`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:composite`
- **What it does:** Blends two TOP texture inputs using operand (over, under, dd, multiply, subtract, difference, screen, cross, inside, outside) and opacity (0..1).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `operand = 'over', opacity = 1.0`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:constant`
- **What it does:** Procedural 2D texture generator (**c on st an t**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `r` = `0`; `g` = `0`; `b` = `0`; `a` = `1`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:convolve`
- **What it does:** Spatial image filter (**c on vo lv e**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `kernel` = `{0`; `divisor` = `1`; `bias` = `0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:cornerpin`
- **What it does:** Coordinate / UV / projection operator (**c or ne rp in**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `tl` = `{0`; `tr` = `{1`; `bl` = `{0`; `br` = `{1`; `extend` = `'zero'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:crop`
- **What it does:** Coordinate / UV / projection operator (**c ro p**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `left` = `0`; `right` = `1`; `bottom` = `0`; `top` = `1`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:cross`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:cubemap`
- **What it does:** Procedural 2D texture generator (**c ub em ap**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:dent`
- **What it does:** Stylized stage-visual effect filter (**d en t**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `widthMin` = `0`; `widthMax` = `0.7`; `cx` = `0`; `cy` = `0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:depth`
- **What it does:** Spatial image filter (**d ep th**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:difference`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:dilate`
- **What it does:** Stylized stage-visual effect filter (**d il at e**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `radius` = `1` (clamped `1..4`); `erode` = `false`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:displace`
- **What it does:** Coordinate / UV / projection operator (**d is pl ac e**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `weightX` = `0.15`; `weightY` = `0.15`; `extend` = `'repeat'`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:edge`
- **What it does:** Spatial image filter (**e dg e**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `strength` = `2`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:emboss`
- **What it does:** Spatial image filter (**e mb os s**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `strength` = `1.5`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:feedback`
- **What it does:** Spatial image filter (**f ee db ac k**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `pulseReset` = `false`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:feedbackedge`
- **What it does:** Stylized stage-visual effect filter (**f ee db ac ke dg e**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `strength=2`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:fit`
- **What it does:** Coordinate / UV / projection operator (**f it**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:flip`
- **What it does:** Coordinate / UV / projection operator (**f li p**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `flipX` = `true`; `flipY` = `false`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:flow`
- **What it does:** Spatial image filter (**f lo w**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `viscosity` = `0.025`; `scale` = `3.5`; `speed` = `0.6`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:function`
- **What it does:** Per-pixel color grading and palette operator (**f un ct io n**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `func` = `'sin'`; `exponent` = `2`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:glsl`
- **What it does:** Spatial image filter (**g ls l**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Default parameters:** `shader = nil`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:glslmulti`
- **What it does:** Spatial image filter (**g ls lm ul ti**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Default parameters:** `shader = nil`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:hsvadjust`
- **What it does:** Per-pixel color grading and palette operator (**h sv ad ju st**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `hueoffset` = `0`; `satmult` = `1`; `valmult` = `1`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:hsvblur`
- **What it does:** Stylized stage-visual effect filter (**h sv bl ur**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `size=3`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:hsvtorgb`
- **What it does:** Per-pixel color grading and palette operator (**h sv to rg b**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:importselect`
- **What it does:** Multi-input blending/routing operator (**i mp or ts el ec t**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:in`
- **What it does:** Multi-input blending/routing operator (**i n**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:inside`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:julia`
- **What it does:** Procedural 2D texture generator (**j ul ia**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `cx` = `0`; `cy` = `0`; `scale` = `1.0`; `iter` = `18` (clamped `4..64`); `cr` = `-0.72`; `ci` = `0.27015`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:layer`
- **What it does:** Multi-input blending/routing operator (**l ay er**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:layermix`
- **What it does:** Multi-input blending/routing operator (**l ay er mi x**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 0.5`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:layout`
- **What it does:** Multi-input blending/routing operator (**l ay ou t**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `align` = `'grid'`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:lensdistort`
- **What it does:** Coordinate / UV / projection operator (**l en sd is to rt**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `k1` = `0.35`; `k2` = `0`; `extend` = `'zero'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:level`
- **What it does:** Per-pixel color grading and palette operator (**l ev el**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `blacklevel` = `0`; `brightness` = `1`; `gamma` = `1`; `contrast` = `1`; `invert` = `0`; `opacity` = `1` (clamped `0..1`)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:lighttunnel`
- **What it does:** Stylized stage-visual effect filter (**l ig ht tu nn el**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `radius` = `0.45`; `cx` = `0`; `cy` = `0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:limit`
- **What it does:** Per-pixel color grading and palette operator (**l im it**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `type` = `'clamp'`; `min` = `0`; `max` = `1`; `quantize` = `0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:lookup`
- **What it does:** Per-pixel color grading and palette operator (**l oo ku p**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `useLuma` = `true`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:lumablur`
- **What it does:** Spatial image filter (**l um ab lu r**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `maxSize` = `5`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:lumalevel`
- **What it does:** Per-pixel color grading and palette operator (**l um al ev el**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `brightness` = `1`; `contrast` = `1`; `gamma` = `1`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:mandelbrot`
- **What it does:** Procedural 2D texture generator (**m an de lb ro t**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `cx` = `0.5`; `cy` = `0`; `scale` = `0.35`; `iter` = `20` (clamped `4..64`)
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:math`
- **What it does:** Per-pixel color grading and palette operator (**m at h**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `preAdd` = `0`; `mult` = `1`; `postAdd` = `0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:matte`
- **What it does:** Multi-input blending/routing operator (**m at te**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 3 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** `channel` = `'luma'`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:mirror`
- **What it does:** Coordinate / UV / projection operator (**m ir ro r**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `axis` = `'both'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:monochrome`
- **What it does:** Per-pixel color grading and palette operator (**m on oc hr om e**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `rWeight` = `0.2989`; `gWeight` = `0.5870`; `bWeight` = `0.1140`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:moviefilein`
- **What it does:** Procedural 2D texture generator (**m ov ie fi le in**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `frames` = `nil`; `fps` = `24`; `speed` = `1.0`; `loop` = `true`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:multiply`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:noise`
- **What it does:** Procedural 2D texture generator (**n oi se**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `type` = `'simplex'`; `period` = `4.0`; `harmonics` = `3` (clamped `1..6`); `harmonicSpread` = `2.0`; `harmonicGain` = `0.5`; `exponent` = `1.0`; `amp` = `0.5`; `offset` = `0.5`; `tx` = `0`; `ty` = `0`; `tz` = `ctx.time * 0.4`; `seed` = `1`; `monochrome` = `true`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:normalmap`
- **What it does:** Spatial image filter (**n or ma lm ap**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Default parameters:** `strength = 3`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:null`
- **What it does:** Multi-input blending/routing operator (**n ul l**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:opencolorio`
- **What it does:** Per-pixel color grading and palette operator (**o pe nc ol or io**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `mode` = `'aces'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:opviewer`
- **What it does:** Multi-input blending/routing operator (**o pv ie we r**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:out`
- **What it does:** Multi-input blending/routing operator (**o ut**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:outside`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:over`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:pack`
- **What it does:** Multi-input blending/routing operator (**p ac k**) that combines or routes connected texture streams into a single RGBA output buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:pixelate`
- **What it does:** Stylized stage-visual effect filter (**p ix el at e**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `pixelSize` = `6`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:pixelrelocator`
- **What it does:** Stylized stage-visual effect filter (**p ix el re lo ca to r**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `weightX=0.2,weightY=0.2`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:pointfilein`
- **What it does:** Procedural 2D texture generator (**p oi nt fi le in**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:pointfileselect`
- **What it does:** Procedural 2D texture generator (**p oi nt fi le se le ct**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:pointillize`
- **What it does:** Stylized stage-visual effect filter (**p oi nt il li ze**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `cellSize` = `8`; `dotScale` = `0.85`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:pointtransform`
- **What it does:** Coordinate / UV / projection operator (**p oi nt tr an sf or m**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `camDist` = `15`; `fov` = `56` (clamped `20..110`); `tx` = `0`; `ty` = `0`; `tz` = `0`; `scale` = `1.0`; `ry` = `0`; `rotSpeedY` = `28`; `rx` = `18`; `rotSpeedX` = `14`; `style` = `'shadedWire'`; `hue` = `195`; `hueShift` = `18`; `pointSize` = `2.8` (clamped `1.0..8.0`)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:popto`
- **What it does:** Procedural 2D texture generator (**p op to**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `mode` = `'color'`; `range` = `20`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:prefiltermap`
- **What it does:** Alias / passthrough operator in `top/TOPTransform.luau` that routes through `TOP:render` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Default parameters:** `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWire', hue = 195, hueShift = 18, pointSize = 2.8`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:projection`
- **What it does:** Coordinate / UV / projection operator (**p ro je ct io n**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `mode` = `'cartesianToPolar'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:projectorblend`
- **What it does:** Stylized stage-visual effect filter (**p ro je ct or bl en d**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `leftSoft` = `0.12`; `rightSoft` = `0.12`; `topSoft` = `0`; `bottomSoft` = `0`; `gamma` = `1.8`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:radialblur`
- **What it does:** Spatial image filter (**r ad ia lb lu r**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `cx` = `0.5`; `cy` = `0.5`; `samples` = `8` (clamped `2..16`); `strength` = `0.25`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:ramp`
- **What it does:** Procedural 2D texture generator (**r am p**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `type` = `'horizontal'`; `phase` = `0`; `period` = `1`; `colorA` = `{0`; `colorB` = `{1`; `stops` = `nil`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:rectangle`
- **What it does:** Procedural 2D texture generator (**r ec ta ng le**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `cx` = `0.5`; `cy` = `0.5`; `sx` = `0.5`; `sy` = `0.5`; `rotate` = `0`; `borderWidth` = `0`; `softness` = `0.02`; `fillColor` = `{1`; `bgColor` = `{0`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:remap`
- **What it does:** Coordinate / UV / projection operator (**r em ap**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `extend` = `'repeat'`; `width` = `ctx.width`; `height` = `ctx.height`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:render`
- **What it does:** Software 3D rasterizer that projects connected SOP meshes and/or POP point clouds into a 2D RGBA TOP buffer with orbiting camera (camDist, ov, otSpeedX, otSpeedY, style such as shadedWire, hue, hueShift, pointSize).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Default parameters:** `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWire', hue = 195, hueShift = 18, pointSize = 2.8`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:renderpass`
- **What it does:** Alias / passthrough operator in `top/TOPTransform.luau` that routes through `TOP:render` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Default parameters:** `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWire', hue = 195, hueShift = 18, pointSize = 2.8`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:renderselect`
- **What it does:** Alias / passthrough operator in `top/TOPTransform.luau` that routes through `TOP:render` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Default parameters:** `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWire', hue = 195, hueShift = 18, pointSize = 2.8`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:rendersimple`
- **What it does:** Alias / passthrough operator in `top/TOPTransform.luau` that routes through `TOP:render` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Default parameters:** `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWire', hue = 195, hueShift = 18, pointSize = 2.8`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:reorder`
- **What it does:** Per-pixel color grading and palette operator (**r eo rd er**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `r` = `'r'`; `g` = `'g'`; `b` = `'b'`; `a` = `'a'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:resolution`
- **What it does:** Coordinate / UV / projection operator (**r es ol ut io n**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:rgbablur`
- **What it does:** Stylized stage-visual effect filter (**r gb ab lu r**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `size=3`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:rgbadelay`
- **What it does:** Stylized stage-visual effect filter (**r gb ad el ay**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `maxFrames` = `16` (clamped `2..32`); `rDelay` = `0`; `gDelay` = `4`; `bDelay` = `8`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:rgbcontrast`
- **What it does:** Stylized stage-visual effect filter (**r gb co nt ra st**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Parameters / sliders:** `rContrast` = `1.2`; `gContrast` = `1`; `bContrast` = `1.2`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:rgbkey`
- **What it does:** Per-pixel color grading and palette operator (**r gb ke y**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `r` = `0`; `g` = `0`; `b` = `0`; `tolerance` = `0.15`; `softness` = `0.05`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:rgbtohsv`
- **What it does:** Per-pixel color grading and palette operator (**r gb to hs v**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:screen`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:script`
- **What it does:** Spatial image filter (**s cr ip t**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Default parameters:** `shader = nil`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:select`
- **What it does:** References and pulls the texture output of any other node by name (	argetOp) without drawing a long wire across the canvas.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** `targetOp` = `nil`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:slope`
- **What it does:** Spatial image filter (**s lo pe**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Default parameters:** `strength = 3`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:spectrum`
- **What it does:** Procedural 2D texture generator (**s pe ct ru m**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `gain` = `2.0`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:ssao`
- **What it does:** Spatial image filter (**s sa o**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Default parameters:** `strength = 1.5`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:stoner`
- **What it does:** Stylized stage-visual effect filter (**s to ne r**) optimized for bold LED wall aesthetics, colorization, and beat-reactive motion.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau`
- **Default parameters:** `tl={0,0},tr={1,0},bl={0,1},br={1,1}`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:subtract`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:svg`
- **What it does:** Procedural 2D texture generator (**s vg**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `points` = `{{0.5`; `fillColor` = `{1`; `bgColor` = `{0`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:switch`
- **What it does:** Selects one of multiple connected TOP inputs using 1-based integer index.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Parameters / sliders:** `index` = `1`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:text`
- **What it does:** Procedural 2D texture generator (**t ex t**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** `width` = `ctx.width`; `height` = `ctx.height`; `bgColor` = `{0`; `text` = `'BLUR'`; `scale` = `3`; `color` = `{1`
- **How to connect:** Plug OUT -> `TOP:hsvadjust`, `TOP:glow`, `TOP:composite`, or directly into `COMP:projectionmapper`.

#### `TOP:texture3d`
- **What it does:** Procedural 2D texture generator (**t ex tu re3d**) that synthesizes a fresh width x height RGBA frame every cook using time/beat phase and its parameters.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:threshold`
- **What it does:** Per-pixel color grading and palette operator (**t hr es ho ld**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `threshold` = `0.5`; `softness` = `0.05`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:tile`
- **What it does:** Coordinate / UV / projection operator (**t il e**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `repeatX` = `2`; `repeatY` = `2`; `reflectX` = `false`; `reflectY` = `false`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:timemachine`
- **What it does:** Spatial image filter (**t im em ac hi ne**) applied across neighboring pixels (such as blur, edge, sharpen, glow, or kernel convolution) on input texture 1.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau`
- **Parameters / sliders:** `cacheSize` = `12` (clamped `2..32`); `width` = `ctx.width`; `height` = `ctx.height`; `shader` = `nil`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

#### `TOP:tonemap`
- **What it does:** Per-pixel color grading and palette operator (**t on em ap**) that reads input texture 1, transforms every pixel's RGB/HSV/luminance channels, and outputs the graded RGBA texture buffer.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau`
- **Parameters / sliders:** `exposure` = `1`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:transform`
- **What it does:** Coordinate / UV / projection operator (**t ra ns fo rm**) that transforms, warps, mirrors, tiles, or renders pixels in 2D or 3D space.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau`
- **Parameters / sliders:** `tx` = `0`; `ty` = `0`; `rotate` = `0`; `sx` = `1`; `sy` = `1`; `extend` = `'zero'`
- **How to connect:** Plug upstream `TOP` IN -> modulate any parameter with a `CHOP` -> OUT into next `TOP` or `COMP:projectionmapper`.

#### `TOP:under`
- **What it does:** Alias / passthrough operator in `top/TOPComposite.luau` that routes through `TOP:composite (blend mode)` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau`
- **Default parameters:** `opacity = 1.0`
- **How to connect:** Plug 2 `TOP` streams IN (A & B) -> OUT into another filter, `TOP:transform`, or `COMP:projectionmapper`.

### CHOP Family (105 Registered Operators)

- **Role:** Audio DSP, LFOs, math, filters, beat clocks, sequencing, and live parameter modulation
- **Typical Input:** 0 to 2+ Channel dictionaries ({ chanName = number | {samples} })
- **Output Type:** Channel dictionary (numbers or sample arrays at sample rate)

#### `CHOP:analyze`
- **What it does:** Math/control-shaping operator (**a na ly ze**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `functionType` = `'average'`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:angle`
- **What it does:** Math/control-shaping operator (**a ng le**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `mode` = `'degToRad'`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:attribute`
- **What it does:** Channel routing/selection operator (**a tt ri bu te**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audioanalysis`
- **What it does:** Audio digital signal processing node (**a ud io an al ys is**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `lowGain` = `1.8` (clamped `0..1`); `midGain` = `2.2` (clamped `0..1`); `highGain` = `2.6` (clamped `0..1`); `kickThreshold` = `1.35`; `snareThreshold` = `1.45`; `smooth` = `0.18`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audioanalyzer`
- **What it does:** Audio digital signal processing node (**a ud io an al yz er**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `analyzer` = `nil`; `gain` = `1.0`; `bins` = `48` (clamped `8..256`)
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:audiobandeq`
- **What it does:** Audio digital signal processing node (**a ud io ba nd eq**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `lowGain` = `1`; `midGain` = `1`; `highGain` = `1`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audiodynamics`
- **What it does:** Audio digital signal processing node (**a ud io dy na mi cs**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `threshold` = `0.6`; `ratio` = `4`; `gate` = `0.02`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audiofilein`
- **What it does:** Signal generator (**a ud io fi le in**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audiofilter`
- **What it does:** Audio digital signal processing node (**a ud io fi lt er**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `type` = `'lowpass'`; `cutoff` = `12`; `q` = `0.707`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audioparaeq`
- **What it does:** Audio digital signal processing node (**a ud io pa ra eq**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `freq` = `10`; `q` = `1.4`; `gainDb` = `6`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audioplay`
- **What it does:** Signal generator (**a ud io pl ay**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audiorender`
- **What it does:** Signal generator (**a ud io re nd er**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:audiospectrum`
- **What it does:** Audio digital signal processing node (**a ud io sp ec tr um**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Default parameters:** `analyzer = nil, gain = 1.0, bins = 48`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:beat`
- **What it does:** Reads the live network beat clock and outputs pm, current bar beat (1..beatsPerBar), amp (0..1 sawtooth inside the current beat), ar, and a 1-frame pulse trigger on every beat boundary.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `beatsPerBar` = `4`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:bind`
- **What it does:** Channel routing/selection operator (**b in d**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:blend`
- **What it does:** Channel routing/selection operator (**b le nd**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Default parameters:** `cross=0.5`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:bulletsolver`
- **What it does:** Math/control-shaping operator (**b ul le ts ol ve r**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:clip`
- **What it does:** Signal generator (**c li p**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:clipblender`
- **What it does:** Signal generator (**c li pb le nd er**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:clock`
- **What it does:** Outputs live timing metrics: seconds, rame, dt, and continuous eat.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:composite`
- **What it does:** Channel routing/selection operator (**c om po si te**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Default parameters:** `combine='add'`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:constant`
- **What it does:** Outputs fixed constant numeric channels defined in channels (default chan1 = 0). Ideal as a base offset, test value, or reference line.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `channels` = `{chan1 = 0}`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:copy`
- **What it does:** Channel routing/selection operator (**c op y**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:count`
- **What it does:** Math/control-shaping operator (**c ou nt**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `reset` = `false`; `min` = `0`; `threshold` = `0.5`; `max` = `7`; `loop` = `true`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:cross`
- **What it does:** Channel routing/selection operator (**c ro ss**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `cross` = `0.5` (clamped `0..1`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:cycle`
- **What it does:** Channel routing/selection operator (**c yc le**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:datto`
- **What it does:** Channel routing/selection operator (**d at to**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `col` = `1`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:delay`
- **What it does:** Math/control-shaping operator (**d el ay**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `frames` = `10` (clamped `1..180`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:delete`
- **What it does:** Channel routing/selection operator (**d el et e**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `channel` = `''`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:envelope`
- **What it does:** Audio digital signal processing node (**e nv el op e**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `attack` = `0.02`; `release` = `0.15`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:event`
- **What it does:** Math/control-shaping operator (**e ve nt**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:expression`
- **What it does:** Math/control-shaping operator (**e xp re ss io n**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `fn` = `nil`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:extend`
- **What it does:** Channel routing/selection operator (**e xt en d**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:fan`
- **What it does:** Math/control-shaping operator (**f an**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `channels` = `4` (clamped `1..32`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:feedback`
- **What it does:** Math/control-shaping operator (**f ee db ac k**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Default parameters:** `targetOp=nil`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:filein`
- **What it does:** Signal generator (**f il ei n**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:filter`
- **What it does:** Math/control-shaping operator (**f il te r**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `width` = `8` (clamped `1..64`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:function`
- **What it does:** Math/control-shaping operator (**f un ct io n**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `func` = `'sin'`; `exponent` = `2`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:gesture`
- **What it does:** Signal generator (**g es tu re**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:handle`
- **What it does:** Signal generator (**h an dl e**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:hold`
- **What it does:** Math/control-shaping operator (**h ol d**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `threshold` = `0.5`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:importselect`
- **What it does:** Channel routing/selection operator (**i mp or ts el ec t**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:in`
- **What it does:** Channel routing/selection operator (**i n**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:info`
- **What it does:** Inspects another node (	argetOp) and exposes its cook_frame and cook_time_ms for diagnostics or profiling.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `targetOp` = `nil`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:interpolate`
- **What it does:** Math/control-shaping operator (**i nt er po la te**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:inversecurve`
- **What it does:** Math/control-shaping operator (**i nv er se cu rv e**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:inversekin`
- **What it does:** Math/control-shaping operator (**i nv er se ki n**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `l1` = `5`; `l2` = `5`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:join`
- **What it does:** Channel routing/selection operator (**j oi n**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:keyboardin`
- **What it does:** Polls UserInputService:IsKeyDown for key (default Space), outputting 1 while held and   otherwise.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `key` = `'Space'`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:keyframe`
- **What it does:** Evaluates a piecewise-linear animation curve defined by [time, value] pairs in keys, looping modulo the final key time when loop = true.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `keys` = `{{0`; `loop` = `true`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:lag`
- **What it does:** Math/control-shaping operator (**l ag**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `lagUp` = `0.05`; `lagDown` = `0.25`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:laser`
- **What it does:** Audio digital signal processing node (**l as er**) that analyzes, filters, compresses, splits into bands, or modifies live audio/envelope channels for lighting and visual reactivity.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau`
- **Parameters / sliders:** `samples` = `12` (clamped `2..128`); `scale` = `0.1`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:lfo`
- **What it does:** Low-Frequency Oscillator generating continuous periodic motion (sin, 	ri, amp, square, pulse, gauss). Supports free Hz timing or BPM lock (syncBpm = true), plus mplitude, offset, and phase. Bind its output channel to any TOP, SOP, POP, or COMP parameter.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `frequency` = `1`; `phase` = `0`; `amplitude` = `1`; `offset` = `0`; `syncBpm` = `false`; `type` = `'sin'`; `channelName` = `'chan1'`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:limit`
- **What it does:** Math/control-shaping operator (**l im it**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `type` = `'clamp'`; `min` = `0`; `max` = `1`; `quantizeStep` = `0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:logic`
- **What it does:** Math/control-shaping operator (**l og ic**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `threshold` = `0.5`; `op` = `'and'`; `invert` = `false`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:lookup`
- **What it does:** Channel routing/selection operator (**l oo ku p**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:math`
- **What it does:** Math/control-shaping operator (**m at h**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `preAdd` = `0`; `mult` = `1`; `postAdd` = `0`; `useRange` = `false`; `fromMin` = `0`; `fromMax` = `1`; `toMin` = `0`; `toMax` = `1`; `combine` = `'add'`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:merge`
- **What it does:** Channel routing/selection operator (**m er ge**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:mousein`
- **What it does:** Outputs current screen cursor coordinates (	x, 	y) and left mouse button state (lselect 0 or 1).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:mouseout`
- **What it does:** Signal generator (**m ou se ou t**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:noise`
- **What it does:** Generates smooth Perlin/simplex noise (math.noise) over time (1 sample for parameter modulation, or up to 512 samples for organic spatial curves).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `period` = `1`; `amp` = `1`; `offset` = `0`; `seed` = `1`; `length` = `1` (clamped `1..512`); `channelName` = `'chan1'`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:null`
- **What it does:** Channel routing/selection operator (**n ul l**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:object`
- **What it does:** Reads a live Roblox BasePart instance's world position (	x,ty,tz) and Euler rotation in degrees (x,ry,rz).
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `part` = `nil`; `value` = `0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:out`
- **What it does:** Channel routing/selection operator (**o ut**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:override`
- **What it does:** Math/control-shaping operator (**o ve rr id e**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:panel`
- **What it does:** Signal generator (**p an el**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:parameter`
- **What it does:** Reads a named parameter (paramName) from another node (	argetOp) and outputs it as a CHOP channel.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `targetOp` = `nil`; `paramName` = `''`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:pattern`
- **What it does:** Wrapper over CHOP:wave that maps cycles to wave period for repeating numeric arrays.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `cycles` = `1`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:perform`
- **What it does:** Outputs live render performance metrics: ps, frame time msec, and rame count.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:phaser`
- **What it does:** Creates a staggered chase array across count (1 to 256) fixtures/elements with adjustable ramp edge width (0.01 to 0.99).
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `count` = `16` (clamped `1..256`); `edge` = `0.25` (clamped `0.01..0.99`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:popto`
- **What it does:** Channel routing/selection operator (**p op to**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:pulse`
- **What it does:** Outputs a single-frame 1 trigger whenever pulse is fired, otherwise holds alue.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `pulse` = `false`; `value` = `0`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:record`
- **What it does:** Channel routing/selection operator (**r ec or d**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `active` = `true`; `maxFrames` = `300` (clamped `10..3600`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:rename`
- **What it does:** Channel routing/selection operator (**r en am e**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `to` = `'chan1'`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:renderpick`
- **What it does:** Signal generator (**r en de rp ic k**) producing live control channels (numbers or sample arrays) over time or beat phase.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Default parameters:** `value=0`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:reorder`
- **What it does:** Channel routing/selection operator (**r eo rd er**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:replace`
- **What it does:** Channel routing/selection operator (**r ep la ce**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:resample`
- **What it does:** Channel routing/selection operator (**r es am pl e**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `length` = `32` (clamped `2..512`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:scan`
- **What it does:** Channel routing/selection operator (**s ca n**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:script`
- **What it does:** Channel routing/selection operator (**s cr ip t**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:scurve`
- **What it does:** Generates a smooth logistic S-curve lookup table (length 2 to 512) controlled by steepness.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `length` = `64` (clamped `2..512`); `steepness` = `3`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:select`
- **What it does:** Channel routing/selection operator (**s el ec t**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `channel` = `'chan1'`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:sequencer`
- **What it does:** Step sequencer cycling through the numeric array steps at stepBeats per step. Outputs current alue and 1-based step index.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `steps` = `{1`; `stepBeats` = `0.5`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:shift`
- **What it does:** Channel routing/selection operator (**s hi ft**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:shuffle`
- **What it does:** Channel routing/selection operator (**s hu ff le**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:slope`
- **What it does:** Math/control-shaping operator (**s lo pe**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:sopto`
- **What it does:** Channel routing/selection operator (**s op to**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:sort`
- **What it does:** Channel routing/selection operator (**s or t**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:speed`
- **What it does:** Math/control-shaping operator (**s pe ed**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `reset` = `false`; `min` = `0`; `max` = `360`; `limitType` = `'loop'`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:splice`
- **What it does:** Channel routing/selection operator (**s pl ic e**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:spring`
- **What it does:** Math/control-shaping operator (**s pr in g**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `springConst` = `40`; `damping` = `6`; `mass` = `1`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:stretch`
- **What it does:** Channel routing/selection operator (**s tr et ch**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:switch`
- **What it does:** Channel routing/selection operator (**s wi tc h**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `index` = `1`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:timecode`
- **What it does:** Splits elapsed runtime seconds into hour, minute, second, rame (at ps), and 	otalSeconds.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `fps` = `30`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:timeline`
- **What it does:** Loops a frame counter between start and endFrame, returning rame, normalized raction (0..1), and seconds.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `start` = `1`; `endFrame` = `600`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:timer`
- **What it does:** Resettable countdown/elapsed timer supporting length, cycle (loop), unning toggle, and one-shot eset. Emits 	imer_seconds, 	imer_fraction (0..1), and done (0 or 1).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `reset` = `false`; `length` = `4`; `running` = `true`; `cycle` = `true`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:timeslice`
- **What it does:** Channel routing/selection operator (**t im es li ce**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:topto`
- **What it does:** Channel routing/selection operator (**t op to**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `mode` = `'average'`; `v` = `0.5`; `u` = `0.5`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:trail`
- **What it does:** Math/control-shaping operator (**t ra il**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `length` = `64` (clamped `2..512`)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:transform`
- **What it does:** Math/control-shaping operator (**t ra ns fo rm**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `tx` = `0`; `ty` = `0`; `tz` = `0`; `rx` = `0`; `ry` = `0`; `rz` = `0`; `sx` = `1`; `sy` = `1`; `sz` = `1`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

#### `CHOP:transformxyz`
- **What it does:** Math/control-shaping operator (**t ra ns fo rm xy z**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:trigger`
- **What it does:** Math/control-shaping operator (**t ri gg er**) that scales, clamps, combines, smooths, triggers, or remaps incoming channel values before binding them to visuals or lighting.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau`
- **Parameters / sliders:** `threshold` = `0.5`; `attack` = `0.04`; `decay` = `0.15`; `sustain` = `0.4`; `release` = `0.3`; `peak` = `1`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:trim`
- **What it does:** Channel routing/selection operator (**t ri m**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** `start` = `1`; `endIdx` = `32`
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:warp`
- **What it does:** Channel routing/selection operator (**w ar p**) that merges, renames, splits, selects, delays, or passes CHOP channels cleanly across the graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `CHOP` (e.g. `CHOP:audio`, `CHOP:lfo`, `CHOP:beat`) IN -> OUT into a parameter bind or next `CHOP`.

#### `CHOP:wave`
- **What it does:** Generates a multi-sample waveform array (length 2 to 1024) across sin, amp, or square shapes, scrolling slowly over time.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau`
- **Parameters / sliders:** `length` = `64` (clamped `2..1024`); `period` = `1`; `phase` = `0`; `amp` = `1`; `offset` = `0`; `type` = `'sin'`
- **How to connect:** Use **Parameter Bind** to link its output channel to a `TOP`, `SOP`, `POP`, or `COMP` slider, or wire OUT into `CHOP:math` / `CHOP:lag`.

### SOP Family (107 Registered Operators)

- **Role:** Procedural 3D geometry, primitives, superformulas, L-systems, deformers, and mesh topology
- **Typical Input:** 0 to 2+ 3D Mesh tables ({ positions, uvs, triangles })
- **Output Type:** 3D Mesh table ({ positions, uvs, triangles })

#### `SOP:add`
- **What it does:** Creates a simple vertex-only SOP from a literal list of [x,y,z] coordinates in points.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `points` = `{{0`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:align`
- **What it does:** 3D mesh deformer (**a li gn**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:arm`
- **What it does:** 3D mesh deformer (**a rm**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:attribute`
- **What it does:** 3D mesh deformer (**a tt ri bu te**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:attributecreate`
- **What it does:** 3D mesh deformer (**a tt ri bu te cr ea te**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:basis`
- **What it does:** 3D mesh topology operator (**b as is**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:blend`
- **What it does:** 3D mesh deformer (**b le nd**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `weight` = `0.5` (clamped `0..1`)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:bonegroup`
- **What it does:** 3D mesh deformer (**b on eg ro up**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:boolean`
- **What it does:** 3D mesh topology operator (**b oo le an**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:box`
- **What it does:** Generates an 8-vertex, 12-triangle UV-mapped rectangular prism of size (sx, sy, sz).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `sx` = `4`; `sy` = `4`; `sz` = `4`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:bridge`
- **What it does:** 3D mesh topology operator (**b ri dg e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:cache`
- **What it does:** 3D mesh topology operator (**c ac he**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `active` = `true`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:cap`
- **What it does:** 3D mesh topology operator (**c ap**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:capture`
- **What it does:** 3D mesh deformer (**c ap tu re**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:captureregion`
- **What it does:** 3D mesh deformer (**c ap tu re re gi on**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:carve`
- **What it does:** 3D mesh topology operator (**c ar ve**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:chopto`
- **What it does:** Turns CHOP 	x/ty/tz channels into a 3D polyline SOP.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:circle`
- **What it does:** Generates a flat radial fan disc with divisions (3..64) triangles and circular UVs.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `radius` = `4`; `divisions` = `20` (clamped `3..64`)
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:clay`
- **What it does:** 3D mesh deformer (**c la y**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:clip`
- **What it does:** 3D mesh topology operator (**c li p**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `originY` = `0`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:convert`
- **What it does:** 3D mesh topology operator (**c on ve rt**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:copy`
- **What it does:** 3D mesh topology operator (**c op y**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `copies` = `4` (clamped `1..48`); `tx` = `2`; `ty` = `0`; `tz` = `0`; `scaleStep` = `1`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:creep`
- **What it does:** 3D mesh topology operator (**c re ep**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:curveclay`
- **What it does:** 3D mesh deformer (**c ur ve cl ay**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:curvesect`
- **What it does:** 3D mesh topology operator (**c ur ve se ct**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:datto`
- **What it does:** Parses numeric (x, y, z) rows of a DAT table into a 3D polyline SOP.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:deform`
- **What it does:** 3D mesh deformer (**d ef or m**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:delete`
- **What it does:** 3D mesh topology operator (**d el et e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:divide`
- **What it does:** 3D mesh topology operator (**d iv id e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:extrude`
- **What it does:** 3D mesh topology operator (**e xt ru de**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `depth` = `1`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:facet`
- **What it does:** 3D mesh topology operator (**f ac et**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:filein`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:fillet`
- **What it does:** 3D mesh topology operator (**f il le t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:fit`
- **What it does:** 3D mesh topology operator (**f it**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `targetSize` = `8`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:font`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:force`
- **What it does:** 3D mesh deformer (**f or ce**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:fractal`
- **What it does:** 3D mesh deformer (**f ra ct al**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `scale` = `1`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:grid`
- **What it does:** Generates a flat triangulated quad plane (ows x cols, clamped 2 to 64) spanning sizeX x sizeZ with normalized UVs.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `sizeX` = `10`; `sizeZ` = `10`; `rows` = `14` (clamped `2..64`); `cols` = `14` (clamped `2..64`)
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:group`
- **What it does:** 3D mesh deformer (**g ro up**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:hole`
- **What it does:** 3D mesh topology operator (**h ol e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:importselect`
- **What it does:** 3D mesh topology operator (**i mp or ts el ec t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:in`
- **What it does:** 3D mesh topology operator (**i n**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:inversecurve`
- **What it does:** 3D mesh topology operator (**i nv er se cu rv e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:isosurface`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:join`
- **What it does:** 3D mesh topology operator (**j oi n**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:joint`
- **What it does:** 3D mesh deformer (**j oi nt**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:lattice`
- **What it does:** 3D mesh deformer (**l at ti ce**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:limit`
- **What it does:** 3D mesh deformer (**l im it**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `min` = `-10`; `max` = `10`; `quantize` = `0`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:line`
- **What it does:** Generates a polyline path of points (2..128) linearly interpolated from p0 to p1.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `p0` = `{-5`; `p1` = `{5`; `points` = `16` (clamped `2..128`); `rows` = `14` (clamped `6..40`); `cols` = `20` (clamped `8..48`); `scale` = `4.5`; `a1` = `1`; `b1` = `1`; `m1` = `6`; `n11` = `1`; `n12` = `1`; `n13` = `1`; `a2` = `1`; `b2` = `1`; `m2` = `6`; `n21` = `1`; `n22` = `1`; `n23` = `1`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:linethick`
- **What it does:** 3D mesh topology operator (**l in et hi ck**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:lod`
- **What it does:** 3D mesh topology operator (**l od**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:lsystem`
- **What it does:** Expands a fractal L-system string (xiom, ule, generations 1..4) and traces a 3D branching turtle path turning by ngle degrees per +/- with [/] branch stack.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `generations` = `3` (clamped `1..4`); `angle` = `25`; `stepLen` = `1.5`; `axiom` = `'F'`; `rule` = `'F[+F]F[-F]F'`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:magnet`
- **What it does:** 3D mesh deformer (**m ag ne t**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `cx` = `0`; `cy` = `0`; `cz` = `0`; `radius` = `6`; `strength` = `2`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:material`
- **What it does:** 3D mesh deformer (**m at er ia l**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:merge`
- **What it does:** 3D mesh topology operator (**m er ge**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:metaball`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:model`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:noise`
- **What it does:** 3D mesh deformer (**n oi se**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `amp` = `1.2`; `period` = `3`; `tz` = `ctx.time*0.7`; `axis` = `'all'`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:null`
- **What it does:** 3D mesh topology operator (**n ul l**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:objectmerge`
- **What it does:** 3D mesh topology operator (**o bj ec tm er ge**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:out`
- **What it does:** 3D mesh topology operator (**o ut**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:particle`
- **What it does:** Stateful CPU particle emitter simulating count (4..300) points with gravity, launch speed, and life recycling into a vertex-only SOP.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `count` = `64` (clamped `4..300`); `gravity` = `-3`; `speed` = `5`; `life` = `2.5`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:point`
- **What it does:** 3D mesh deformer (**p oi nt**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:polyloft`
- **What it does:** 3D mesh topology operator (**p ol yl of t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:polypatch`
- **What it does:** 3D mesh topology operator (**p ol yp at ch**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:polyreduce`
- **What it does:** 3D mesh topology operator (**p ol yr ed uc e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:polyspline`
- **What it does:** 3D mesh topology operator (**p ol ys pl in e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:polystitch`
- **What it does:** 3D mesh topology operator (**p ol ys ti tc h**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:popto`
- **What it does:** Converts a POP point cloud's positions into a vertex-only SOP.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:primitive`
- **What it does:** 3D mesh deformer (**p ri mi ti ve**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:profile`
- **What it does:** 3D mesh topology operator (**p ro fi le**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:project`
- **What it does:** 3D mesh topology operator (**p ro je ct**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:rails`
- **What it does:** 3D mesh topology operator (**r ai ls**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:raster`
- **What it does:** 3D mesh topology operator (**r as te r**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:ray`
- **What it does:** 3D mesh topology operator (**r ay**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:rectangle`
- **What it does:** Generates a 4-vertex, 2-triangle flat screen quad of size (sx, sy).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `sx` = `6`; `sy` = `4`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:refine`
- **What it does:** 3D mesh topology operator (**r ef in e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:resample`
- **What it does:** 3D mesh topology operator (**r es am pl e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:revolve`
- **What it does:** 3D mesh topology operator (**r ev ol ve**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `divisions` = `18` (clamped `4..40`)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:script`
- **What it does:** 3D mesh topology operator (**s cr ip t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:select`
- **What it does:** 3D mesh topology operator (**s el ec t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:sequenceblend`
- **What it does:** 3D mesh deformer (**s eq ue nc eb le nd**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Default parameters:** `weight=0.5`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:skin`
- **What it does:** 3D mesh topology operator (**s ki n**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:sort`
- **What it does:** 3D mesh topology operator (**s or t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:sphere`
- **What it does:** Generates a UV-mapped triangulated sphere of adius with ows (4..40) and cols (6..48).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `radius` = `4`; `rows` = `12` (clamped `4..40`); `cols` = `18` (clamped `6..48`)
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:spring`
- **What it does:** 3D mesh deformer (**s pr in g**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `springConst` = `25`; `damping` = `4`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:sprinkle`
- **What it does:** 3D mesh topology operator (**s pr in kl e**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `count` = `100` (clamped `1..800`)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:sprite`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:stitch`
- **What it does:** 3D mesh topology operator (**s ti tc h**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:subdivide`
- **What it does:** 3D mesh topology operator (**s ub di vi de**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `depth` = `1` (clamped `1..2`)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:superformula`
- **What it does:** Alias of SOP:superquad evaluating the 3D Gielis superformula.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `rows=14,cols=20,scale=4.5,m1=6,m2=6`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:superquad`
- **What it does:** Evaluates the 3D Gielis superformula (m1,m2,a1,b1,n11..n23) to build organic star-like, crystalline, or alien sculpted 3D shells.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `rows=14,cols=20,scale=4.5,m1=6,m2=6`
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:surfsect`
- **What it does:** 3D mesh topology operator (**s ur fs ec t**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:sweep`
- **What it does:** 3D mesh topology operator (**s we ep**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:switch`
- **What it does:** 3D mesh topology operator (**s wi tc h**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** `index` = `1`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:text`
- **What it does:** Alias / passthrough operator in `sop/SOPPrimitives.luau` that routes through `SOP:sphere` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Default parameters:** `radius=3`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:texture`
- **What it does:** 3D mesh deformer (**t ex tu re**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:torus`
- **What it does:** Generates a closed triangulated donut mesh with majorRadius, minorRadius, ows (6..40), and cols (8..48).
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `majorRadius` = `4`; `minorRadius` = `1.4`; `rows` = `14` (clamped `6..40`); `cols` = `20` (clamped `8..48`)
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:trace`
- **What it does:** 3D mesh topology operator (**t ra ce**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:trail`
- **What it does:** 3D mesh topology operator (**t ra il**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:transform`
- **What it does:** 3D mesh deformer (**t ra ns fo rm**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `tx` = `0`; `ty` = `0`; `tz` = `0`; `sx` = `1`; `sy` = `1`; `sz` = `1`; `rx` = `0`; `ry` = `0`; `rz` = `0`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:trim`
- **What it does:** 3D mesh topology operator (**t ri m**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:tristrip`
- **What it does:** 3D mesh topology operator (**t ri st ri p**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:tube`
- **What it does:** Generates a tapered open cylinder/cone mesh between adius1 (bottom) and adius2 (top) of height.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau`
- **Parameters / sliders:** `radius1` = `2`; `radius2` = `2`; `height` = `8`; `cols` = `18` (clamped `4..48`); `rows` = `8` (clamped `1..24`)
- **How to connect:** Plug OUT -> `SOP:noise` / deformer -> `TOP:render` (or `COMP:geometry` input 1).

#### `SOP:twist`
- **What it does:** 3D mesh deformer (**t wi st**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** `strength` = `35`
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:vertex`
- **What it does:** 3D mesh deformer (**v er te x**) that displaces, twists, bends, scales, or animates vertices from input mesh 1 before rendering.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

#### `SOP:wireframe`
- **What it does:** 3D mesh topology operator (**w ir ef ra me**) that merges, subdivides, sorts, copies, converts, or restructures vertices and faces.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `SOP` IN -> OUT into next deformer, `POP:sopto`, or `TOP:render`.

### POP Family (96 Registered Operators)

- **Role:** 3D particle swarms, geometric point distributions, forces, attributes, and conversions
- **Typical Input:** 0 to 2+ Point cloud tables ({ count, px, py, pz, r, g, b, scale })
- **Output Type:** Point cloud table

#### `POP:accumulate`
- **What it does:** Point-cloud topology operator (**a cc um ul at e**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:analyze`
- **What it does:** Point-cloud force/math operator (**a na ly ze**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:attribute`
- **What it does:** Point-cloud force/math operator (**a tt ri bu te**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:attributecombine`
- **What it does:** Point-cloud force/math operator (**a tt ri bu te co mb in e**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:attributeconvert`
- **What it does:** Point-cloud force/math operator (**a tt ri bu te co nv er t**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:blend`
- **What it does:** Point-cloud topology operator (**b le nd**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** `weight` = `0.5` (clamped `0..1`)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:box`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:cache`
- **What it does:** Point-cloud force/math operator (**c ac he**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:cacheblend`
- **What it does:** Point-cloud force/math operator (**c ac he bl en d**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:cacheselect`
- **What it does:** Point-cloud force/math operator (**c ac he se le ct**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:chopto`
- **What it does:** Converts 	x/ty/tz (or x/y/z) sample arrays from a CHOP into 3D points.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:circle`
- **What it does:** Places count (3 to 300) points evenly in a horizontal ring of adius on the XZ plane.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `count` = `48` (clamped `3..300`); `radius` = `8`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:connectivity`
- **What it does:** Point-cloud topology operator (**c on ne ct iv it y**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:convert`
- **What it does:** Point-cloud topology operator (**c on ve rt**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:copy`
- **What it does:** Point-cloud topology operator (**c op y**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:curve`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:datto`
- **What it does:** Parses numeric (x, y, z) rows from a DAT table into 3D points.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:delete`
- **What it does:** Point-cloud topology operator (**d el et e**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:dimension`
- **What it does:** Point-cloud force/math operator (**d im en si on**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:extrude`
- **What it does:** Point-cloud topology operator (**e xt ru de**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:facet`
- **What it does:** Point-cloud topology operator (**f ac et**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:feedback`
- **What it does:** Point-cloud force/math operator (**f ee db ac k**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Default parameters:** `targetOp=nil`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:field`
- **What it does:** Point-cloud force/math operator (**f ie ld**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:filein`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:forceradial`
- **What it does:** Point-cloud force/math operator (**f or ce ra di al**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `cx` = `0`; `cy` = `0`; `cz` = `0`; `strength` = `4`; `vortex` = `2`; `radius` = `20`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:glsl`
- **What it does:** Point-cloud topology operator (**g ls l**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Default parameters:** `kernel=nil`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:glsladvanced`
- **What it does:** Point-cloud topology operator (**g ls la dv an ce d**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Default parameters:** `kernel=nil`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:glslcopy`
- **What it does:** Point-cloud topology operator (**g ls lc op y**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Default parameters:** `kernel=nil`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:glslcreate`
- **What it does:** Point-cloud topology operator (**g ls lc re at e**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Default parameters:** `kernel=nil`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:glslselect`
- **What it does:** Point-cloud topology operator (**g ls ls el ec t**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Default parameters:** `kernel=nil`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:grid`
- **What it does:** Generates a 3D lattice point cloud (
x * ny * nz, up to 36x16x36) spanning (sx,sy,sz) with HSV rainbow vertex coloring.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `nx` = `12` (clamped `1..36`); `ny` = `1` (clamped `1..16`); `nz` = `12` (clamped `1..36`); `sx` = `24`; `sy` = `4`; `sz` = `24`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:group`
- **What it does:** Point-cloud topology operator (**g ro up**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:histogram`
- **What it does:** Point-cloud force/math operator (**h is to gr am**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:importselect`
- **What it does:** Point-cloud topology operator (**i mp or ts el ec t**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:in`
- **What it does:** Point-cloud topology operator (**i n**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:limit`
- **What it does:** Point-cloud force/math operator (**l im it**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `min` = `-15`; `max` = `15`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:line`
- **What it does:** Places count (2 to 300) evenly spaced points along the X axis spanning length.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `count` = `32` (clamped `2..300`); `length` = `20`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:linebreak`
- **What it does:** Point-cloud topology operator (**l in eb re ak**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:linedivide`
- **What it does:** Point-cloud topology operator (**l in ed iv id e**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:linemetrics`
- **What it does:** Point-cloud topology operator (**l in em et ri cs**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:lineresample`
- **What it does:** Point-cloud topology operator (**l in er es am pl e**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:linesmooth`
- **What it does:** Point-cloud topology operator (**l in es mo ot h**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:linethick`
- **What it does:** Point-cloud topology operator (**l in et hi ck**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:lookupattribute`
- **What it does:** Point-cloud force/math operator (**l oo ku pa tt ri bu te**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:lookupchannel`
- **What it does:** Point-cloud force/math operator (**l oo ku pc ha nn el**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:lookuptexture`
- **What it does:** Point-cloud force/math operator (**l oo ku pt ex tu re**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 2 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `span` = `24`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:math`
- **What it does:** Point-cloud force/math operator (**m at h**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `mult` = `1`; `add` = `0`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:mathcombine`
- **What it does:** Point-cloud force/math operator (**m at hc om bi ne**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:mathmix`
- **What it does:** Point-cloud force/math operator (**m at hm ix**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:merge`
- **What it does:** Point-cloud topology operator (**m er ge**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:neighbor`
- **What it does:** Point-cloud force/math operator (**n ei gh bo r**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:noise`
- **What it does:** Point-cloud force/math operator (**n oi se**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `amp` = `2.5`; `period` = `6`; `speed` = `0.7`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:normal`
- **What it does:** Point-cloud force/math operator (**n or ma l**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:normalize`
- **What it does:** Point-cloud force/math operator (**n or ma li ze**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `radius` = `10`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:null`
- **What it does:** Point-cloud topology operator (**n ul l**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:out`
- **What it does:** Point-cloud topology operator (**o ut**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:particle`
- **What it does:** Point-cloud force/math operator (**p ar ti cl e**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `count` = `120` (clamped `8..400`); `gravity` = `-3`; `drag` = `0.96` (clamped `0.5..1`); `turbulence` = `3.5`; `life` = `3`; `spread` = `4`; `speed` = `6`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:pattern`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:phaser`
- **What it does:** Point-cloud force/math operator (**p ha se r**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:plane`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:point`
- **What it does:** Point-cloud topology operator (**p oi nt**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:pointfilein`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:pointgenerator`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:polygonize`
- **What it does:** Point-cloud topology operator (**p ol yg on iz e**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:primitive`
- **What it does:** Point-cloud topology operator (**p ri mi ti ve**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:projection`
- **What it does:** Point-cloud topology operator (**p ro je ct io n**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:proximity`
- **What it does:** Point-cloud force/math operator (**p ro xi mi ty**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:quantize`
- **What it does:** Point-cloud force/math operator (**q ua nt iz e**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `step` = `1`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:random`
- **What it does:** Scatters count (4 to 600) randomly positioned rainbow-colored points inside a cube of edge spread.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `count` = `140` (clamped `4..600`); `spread` = `16`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:ray`
- **What it does:** Point-cloud force/math operator (**r ay**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:rectangle`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:rerange`
- **What it does:** Point-cloud force/math operator (**r er an ge**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:revolve`
- **What it does:** Point-cloud topology operator (**r ev ol ve**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:script`
- **What it does:** Point-cloud topology operator (**s cr ip t**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Default parameters:** `kernel=nil`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:select`
- **What it does:** Point-cloud topology operator (**s el ec t**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:skin`
- **What it does:** Point-cloud topology operator (**s ki n**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:skindeform`
- **What it does:** Point-cloud topology operator (**s ki nd ef or m**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:sopto`
- **What it does:** Converts the vertices of any SOP 3D mesh into a POP point cloud.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:sort`
- **What it does:** Point-cloud topology operator (**s or t**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:sphere`
- **What it does:** Distributes count (8 to 600) points evenly over a sphere of adius using the golden-angle Fibonacci spiral.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `count` = `140` (clamped `8..600`); `radius` = `10`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:sprinkle`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:subdivide`
- **What it does:** Point-cloud topology operator (**s ub di vi de**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:switch`
- **What it does:** Point-cloud topology operator (**s wi tc h**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** `index` = `1`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:text`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:texturemap`
- **What it does:** Point-cloud topology operator (**t ex tu re ma p**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:timefilter`
- **What it does:** Point-cloud force/math operator (**t im ef il te r**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:topology`
- **What it does:** Point-cloud topology operator (**t op ol og y**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:topto`
- **What it does:** Converts any TOP texture buffer into a 3D depth-displaced point cloud, sampling every (stepX, stepY) pixels and pushing Z depth by pixel luminance times depthAmp.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `stepX` = `8`; `stepY` = `8`; `widthStuds` = `24`; `heightStuds` = `14`; `depthAmp` = `4`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:torus`
- **What it does:** Builds a 3D donut point cloud from ings x segs points with majorRadius and minorRadius.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Parameters / sliders:** `rings` = `14` (clamped `4..32`); `segs` = `14` (clamped `4..32`); `majorRadius` = `8`; `minorRadius` = `2.5`
- **How to connect:** Plug OUT -> `POP` force/math node -> `TOP:render` (renders glowing 3D dots onto LED walls).

#### `POP:trace`
- **What it does:** Point-cloud topology operator (**t ra ce**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:trail`
- **What it does:** Point-cloud topology operator (**t ra il**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** `frames` = `6` (clamped `1..16`); `kernel` = `nil`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:transform`
- **What it does:** Point-cloud force/math operator (**t ra ns fo rm**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `tx` = `0`; `ty` = `0`; `tz` = `0`; `scale` = `1`; `ry` = `0`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:triangulate`
- **What it does:** Point-cloud topology operator (**t ri an gu la te**) that merges, filters, sorts, resamples, or combines particle streams.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:trig`
- **What it does:** Point-cloud force/math operator (**t ri g**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:tube`
- **What it does:** Alias / passthrough operator in `pop/POPGenerators.luau` that routes through `POP:grid` (or passes input 1 straight through when connected), keeping TouchDesigner patch compatibility intact.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau`
- **Default parameters:** `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

#### `POP:twist`
- **What it does:** Point-cloud force/math operator (**t wi st**) pushing, attracting, spiraling, coloring, or transforming every particle's position, color, or scale.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau`
- **Parameters / sliders:** `strength` = `20`
- **How to connect:** Plug upstream `POP` IN -> OUT into another force node, `SOP:popto`, or `TOP:render`.

### DAT Family (43 Registered Operators)

- **Role:** Data tables, CSV/JSON/text manipulation, sorting, filtering, and lookups
- **Typical Input:** 0 to 2+ Text / Table structures ({ rows, cols, text })
- **Output Type:** Text / Table structure

#### `DAT:chopexecute`
- **What it does:** Data Operator (**c ho pe xe cu te**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `channel` = `'chan1'`; `threshold` = `0.5`; `onValueChange` = `nil`; `onOffToOn` = `nil`; `onOnToOff` = `nil`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:chopto`
- **What it does:** Data Operator (**c ho pt o**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:choptodat`
- **What it does:** Data Operator (**c ho pt od at**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:clip`
- **What it does:** Data Operator (**c li p**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:convert`
- **What it does:** Data Operator (**c on ve rt**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `splitChar` = `'`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:datexecute`
- **What it does:** Data Operator (**d at ex ec ut e**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:error`
- **What it does:** Data Operator (**e rr or**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:evaluate`
- **What it does:** Data Operator (**e va lu at e**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:examine`
- **What it does:** Data Operator (**e xa mi ne**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:execute`
- **What it does:** Data Operator (**e xe cu te**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:fifo`
- **What it does:** Data Operator (**f if o**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `maxLines` = `32`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:in`
- **What it does:** Data Operator (**i n**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:info`
- **What it does:** Data Operator (**i nf o**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:insert`
- **What it does:** Data Operator (**i ns er t**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:json`
- **What it does:** Data Operator (**j so n**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `jsonText` = `'{}'`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:keyboardin`
- **What it does:** Data Operator (**k ey bo ar di n**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:lookup`
- **What it does:** Data Operator (**l oo ku p**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:mediafileinfo`
- **What it does:** Data Operator (**m ed ia fi le in fo**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:merge`
- **What it does:** Data Operator (**m er ge**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:null`
- **What it does:** Data Operator (**n ul l**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:opexecute`
- **What it does:** Data Operator (**o pe xe cu te**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:opfind`
- **What it does:** Data Operator (**o pf in d**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `family` = `''`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:out`
- **What it does:** Data Operator (**o ut**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:panelexecute`
- **What it does:** Data Operator (**p an el ex ec ut e**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:parameter`
- **What it does:** Data Operator (**p ar am et er**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:parameterexecute`
- **What it does:** Data Operator (**p ar am et er ex ec ut e**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:pargroupexecute`
- **What it does:** Data Operator (**p ar gr ou pe xe cu te**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:perform`
- **What it does:** Data Operator (**p er fo rm**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:popto`
- **What it does:** Data Operator (**p op to**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:renderpick`
- **What it does:** Data Operator (**r en de rp ic k**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:reorder`
- **What it does:** Data Operator (**r eo rd er**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:script`
- **What it does:** Data Operator (**s cr ip t**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:select`
- **What it does:** Data Operator (**s el ec t**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `rowStart` = `1`; `rowEnd` = `#inp.rows`; `colStart` = `1`; `colEnd` = `100`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:sopto`
- **What it does:** Data Operator (**s op to**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:sort`
- **What it does:** Data Operator (**s or t**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `col` = `1`; `reverse` = `false`; `numeric` = `false`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:substitute`
- **What it does:** Data Operator (**s ub st it ut e**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `before` = `''`; `after` = `''`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:switch`
- **What it does:** Data Operator (**s wi tc h**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `index` = `1`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:table`
- **What it does:** Data Operator (**t ab le**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `rows` = `{}`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:text`
- **What it does:** Data Operator (**t ex t**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `text` = `''`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:transpose`
- **What it does:** Data Operator (**t ra ns po se**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:web`
- **What it does:** Data Operator (**w eb**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:webclient`
- **What it does:** Data Operator (**w eb cl ie nt**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

#### `DAT:xml`
- **What it does:** Data Operator (**x ml**) reading, filtering, transforming, sorting, or formatting structured tables/text strings inside the node graph.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau`
- **Parameters / sliders:** `xmlText` = `''`
- **How to connect:** Plug upstream `DAT` (or configure rows/text) -> OUT into `SOP:datto`, `POP:datto`, or downstream `DAT`.

### MAT Family (13 Registered Operators)

- **Role:** Shading styles, PBR/wireframe/constant/toon materials for 3D rendering
- **Typical Input:** 0 to 1+ Upstream material/texture inputs
- **Output Type:** Material descriptor table ({ kind, color, ... })

#### `MAT:constant`
- **What it does:** Material Operator (**c on st an t**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `color` = `{1`; `transparency` = `0`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:depth`
- **What it does:** Material Operator (**d ep th**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `near` = `1`; `far` = `100`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:glsl`
- **What it does:** Material Operator (**g ls l**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Default parameters:** `color = {1, 1, 1}`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:in`
- **What it does:** Material Operator (**i n**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:line`
- **What it does:** Material Operator (**l in e**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `color` = `{1`; `width` = `0.25`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:null`
- **What it does:** Material Operator (**n ul l**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:out`
- **What it does:** Material Operator (**o ut**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:pbr`
- **What it does:** Material Operator (**p br**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `color` = `{1`; `emissiveColor` = `{0`; `emissiveStrength` = `0`; `transparency` = `0`; `colorMapContent` = `nil`; `emissiveMaskContent` = `nil`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:phong`
- **What it does:** Material Operator (**p ho ng**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `color` = `{0.8`; `reflectance` = `0.25`; `transparency` = `0`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:pointsprite`
- **What it does:** Material Operator (**p oi nt sp ri te**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `color` = `{1`; `size` = `0.4`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:select`
- **What it does:** Material Operator (**s el ec t**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** None (direct passthrough or automatic input evaluation)
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:switch`
- **What it does:** Material Operator (**s wi tc h**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 1 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `index` = `1`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

#### `MAT:wireframe`
- **What it does:** Material Operator (**w ir ef ra me**) defining surface shading properties (color, transparency, lighting model, wireframe/constant/PBR style) attached to COMP:geometry input 2.
- **Inputs used:** 0 | **Source:** `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau`
- **Parameters / sliders:** `color` = `{0.4`; `lineThickness` = `0.06`
- **How to connect:** Plug OUT -> `COMP:geometry` input 2 to style 3D meshes before rendering.

---

## 21. Complete 150 Built-in Laser Presets

Extracted directly from `src/Core/LaserPresets/meta.luau` (frame data stored across `Chunk_1.luau`..`Chunk_4.luau`). Each beam token supports `0` (off), `1` (full), `n<0..1>`, and colon tokens `t<trans>`, `e<emission>`, `w<width 0.01..20>`, `c<rrggbb>`, `p<pan 0..255>`, `l<tilt 0..255>`. Presets store 15 slots and resample cleanly to any target beam count (including the 12-beam editor).

### advanced (15 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `meteor` | Meteor |
| `breathing` | Breathing |
| `flicker` | Flicker |
| `sparkle` | Sparkle |
| `firework` | Firework |
| `explosion` | Explosion |
| `stacking` | Stacking |
| `adv-lighthouse` | Lighthouse |
| `adv-morse` | Morse Code |
| `adv-glitch` | Glitch |
| `adv-heartbeat` | Heartbeat |
| `adv-lightning` | Lightning |
| `adv-confetti` | Confetti |
| `adv-phantom` | Phantom |
| `adv-vortex` | Vortex |

### ambient (12 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `ambient-drift` | Drift |
| `ambient-glow` | Glow |
| `ambient-tide` | Tide |
| `ambient-mist` | Mist |
| `ambient-dawn` | Dawn |
| `ambient-dusk` | Dusk |
| `ambient-zen` | Zen |
| `ambient-forest` | Forest |
| `ambient-aurora` | Aurora |
| `ambient-clouds` | Clouds |
| `ambient-breeze` | Breeze |
| `ambient-embers` | Embers |

### celebration (12 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `celeb-confetti` | Confetti |
| `celeb-fireworks` | Fireworks |
| `celeb-party` | Party |
| `celeb-birthday` | Birthday |
| `celeb-newyear` | New Year |
| `celeb-champagne` | Champagne |
| `celeb-streamers` | Streamers |
| `celeb-applause` | Applause |
| `celeb-fanfare` | Fanfare |
| `celeb-rave` | Rave |
| `celeb-disco` | Disco |
| `celeb-carnival` | Carnival |

### chase (8 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `chase` | Chase |
| `chase-reverse` | Chase Reverse |
| `chase-comet` | Chase Comet |
| `chase-multi` | Chase Multi |
| `chase-ping-pong` | Chase Ping Pong |
| `chase-spread` | Chase Spread |
| `chase-cross` | Chase Cross |
| `chase-dual` | Chase Dual |

### color (12 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `rainbow-cycle` | Rainbow Cycle |
| `color-wash` | Color Wash |
| `color-bounce` | Color Bounce |
| `color-fade` | Color Fade |
| `color-sunset` | Color Sunset |
| `color-ocean` | Color Ocean |
| `color-aurora` | Color Aurora |
| `color-fire` | Color Fire |
| `color-neon` | Color Neon |
| `color-pastel-sweep` | Color Pastel Sweep |
| `color-thermal` | Color Thermal |
| `color-christmas` | Color Christmas |

### geometric (12 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `geo-circle` | Circle |
| `geo-diamond` | Diamond |
| `geo-triangle` | Triangle |
| `geo-square` | Square |
| `geo-hexagon` | Hexagon |
| `geo-star` | Star |
| `geo-cross` | Cross |
| `geo-spiral` | Spiral |
| `geo-fan` | Fan |
| `geo-arch` | Arch |
| `geo-symmetry` | Symmetry |
| `geo-zigzag` | Zigzag |

### motion (12 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `motion-orbit` | Orbit |
| `motion-helix` | Helix |
| `motion-pendulum` | Pendulum |
| `motion-carousel` | Carousel |
| `motion-bounce` | Bounce |
| `motion-slingshot` | Slingshot |
| `motion-whirlpool` | Whirlpool |
| `motion-windmill` | Windmill |
| `motion-sway` | Sway |
| `motion-drift` | Drift |
| `motion-tumble` | Tumble |
| `motion-wave` | Wave |

### pattern (15 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `strobe` | Strobe |
| `rand-individual` | Random Individual |
| `rand-fixture` | Random Fixture |
| `alternate` | Alternate |
| `center-out` | Center Out |
| `center-in` | Center In |
| `split` | Split |
| `collision` | Collision |
| `cascade` | Cascade |
| `twinkle` | Twinkle |
| `pattern-v` | V Pattern |
| `pattern-checker` | Checker |
| `pattern-scanner` | Scanner |
| `pattern-matrix` | Matrix |
| `pattern-knight-rider` | Knight Rider |

### rhythm (10 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `rhythm-beat` | Beat |
| `rhythm-double` | Double Beat |
| `rhythm-half` | Half Time |
| `rhythm-swing` | Swing |
| `rhythm-gallop` | Gallop |
| `rhythm-build` | Build Up |
| `rhythm-drop` | Drop |
| `rhythm-stutter` | Stutter |
| `rhythm-march` | March |
| `rhythm-breakdown` | Breakdown |

### theatrical (10 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `drama-spotlight` | Spotlight |
| `drama-sweep` | Sweep |
| `drama-reveal` | Reveal |
| `drama-blackout` | Blackout |
| `drama-thunder` | Thunder |
| `drama-curtain` | Curtain |
| `drama-encore` | Encore |
| `drama-overture` | Overture |
| `drama-crescendo` | Crescendo |
| `drama-silhouette` | Silhouette |

### transition (12 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `trans-fade` | Fade |
| `trans-wipe` | Wipe |
| `trans-dissolve` | Dissolve |
| `trans-iris` | Iris |
| `trans-blinds` | Blinds |
| `trans-push` | Push |
| `trans-slide` | Slide |
| `trans-zoom` | Zoom |
| `trans-spin` | Spin |
| `trans-shatter` | Shatter |
| `trans-merge` | Merge |
| `trans-peel` | Peel |

### wave (20 presets)

| Preset ID | Display Name |
| :--- | :--- |
| `wave-up` | Wave Up |
| `wave-down` | Wave Down |
| `wave-in` | Wave In |
| `wave-out` | Wave Out |
| `wave-left` | Wave Left |
| `wave-right` | Wave Right |
| `wave-circular` | Wave Circular |
| `wave-spiral` | Wave Spiral |
| `wave-rainbow` | Wave Rainbow |
| `wave-sequential` | Wave Sequential |
| `wave-reverse` | Wave Reverse |
| `wave-random` | Wave Random |
| `wave-pulse` | Wave Pulse |
| `wave-sinusoidal` | Wave Sinusoidal |
| `wave-bounce` | Wave Bounce |
| `wave-zigzag` | Wave Zigzag |
| `wave-diamond` | Wave Diamond |
| `wave-figure8` | Wave Figure 8 |
| `wave-sweep` | Wave Sweep |
| `wave-ripple` | Wave Ripple |

---

## 22. Complete 91-File Source Code Inventory & Function Index

| File Path | Lines | Bytes | Key Public Functions |
| :--- | :---: | :---: | :--- |
| `src/Core/AddonCatalog.luau` | 515 | 40941 | (data / presets / bootstrap) |
| `src/Core/Bootstrap.server.luau` | 76 | 2295 | (data / presets / bootstrap) |
| `src/Core/DefaultShow.luau` | 749 | 56561 | (data / presets / bootstrap) |
| `src/Core/FixtureSpecs.luau` | 934 | 37934 | (data / presets / bootstrap) |
| `src/Core/LaserPresetCatalog.luau` | 340 | 10243 | `catalog.getMeta``, ``catalog.getMetaItem``, ``catalog.getById``, ``catalog.toFrameEditorData``, ``catalog.mapBeamTo15``, ``catalog.sampleFrameSlot` |
| `src/Core/LaserPresets/Chunk_1.luau` | 141 | 165023 | (data / presets / bootstrap) |
| `src/Core/LaserPresets/Chunk_2.luau` | 300 | 159104 | (data / presets / bootstrap) |
| `src/Core/LaserPresets/Chunk_3.luau` | 305 | 143757 | (data / presets / bootstrap) |
| `src/Core/LaserPresets/Chunk_4.luau` | 25 | 64972 | (data / presets / bootstrap) |
| `src/Core/LaserPresets/meta.luau` | 186 | 12236 | (data / presets / bootstrap) |
| `src/Core/LocaleDocs.luau` | 622 | 120924 | (data / presets / bootstrap) |
| `src/Core/LocaleDocsExtra.luau` | 307 | 45717 | (data / presets / bootstrap) |
| `src/Core/LocaleExtra.luau` | 622 | 94764 | (data / presets / bootstrap) |
| `src/Core/OmegaFX/Core/Settings.luau` | 9 | 249 | (data / presets / bootstrap) |
| `src/Core/OmegaFX/FiringModule.luau` | 2095 | 60328 | `SmokeLightController.Attach``, ``handle:Stop``, ``handle:StopSmoke` |
| `src/Core/OmegaFX/SequenceLayout.luau` | 271 | 8095 | `SequenceLayout.Cancel``, ``SequenceLayout.Run` |
| `src/Core/Palette.luau` | 1306 | 45298 | `common.deepCopy``, ``common.guid``, ``common.tween``, ``common.hsvToColor3``, ``common.color3ToHsv100``, ``common.formatNumber``, ``common.formatDuration``, ``common.formatHour12``, ``common.formatTimeAgo``, ``common.isLightColor``, ``common.log``, ``common.setIconColor` |
| `src/Core/PyroCatalog.luau` | 107 | 9306 | `catalog.getOmegaEffects``, ``catalog.getPyroById``, ``catalog.getFireworkById` |
| `src/Core/Theme.luau` | 133 | 4410 | `Theme.titleCase` |
| `src/README.server.luau` | 43 | 2263 | (data / presets / bootstrap) |
| `src/Stages/Main/Config/CustomFixtures.luau` | 6 | 239 | (data / presets / bootstrap) |
| `src/Stages/Main/Config/Settings.luau` | 128 | 5177 | (data / presets / bootstrap) |
| `src/Stages/Main/Rig/drones/Positions.luau` | 3866 | 62971 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/AppMain.client.luau` | 885 | 34724 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Addons.luau` | 2102 | 73008 | `addonsUi.init``, ``addonsUi.setSpotWashEnabled``, ``addonsUi.getActiveHoistTargetIds``, ``addonsUi.findDisplayGroups``, ``addonsUi.openAddonsModal``, ``addonsUi.openGradientModal``, ``addonsUi.openAboutModal` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/AudioEngine.luau` | 826 | 27299 | `audioEngine.applyFilterGraph``, ``audioEngine.setSpeedPitch``, ``audioEngine.playSong``, ``audioEngine.stopSong``, ``audioEngine.togglePause``, ``audioEngine.seekTo``, ``audioEngine.stepSong``, ``audioEngine.getSelectedSpeakerNames``, ``audioEngine.getTargetSummary``, ``audioEngine.setBand``, ``audioEngine.setAllBands``, ``audioEngine.setEq` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/CamsEngine.luau` | 699 | 23876 | `cams.getCameraList``, ``cams.getFocusPoints``, ``cams.findCamByName``, ``cams.getState``, ``cams.getCurrentCFrame``, ``cams.setWatching``, ``cams.triggerCue``, ``cams.applyPatch``, ``cams.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Canvas.luau` | 750 | 24783 | `canvasMod.init``, ``canvasMod.mount``, ``obj.applyTheme``, ``obj.cancelDraw``, ``obj.beginDraw``, ``obj.acceptDraw``, ``obj.refresh` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Cascade3DEditor.luau` | 1249 | 47952 | `editor.init``, ``editor.open` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Cascade3DEngine.luau` | 525 | 16204 | `cascade.init``, ``cascade.getEmitterCFrame``, ``cascade.shapeDistance``, ``cascade.sampleRamp``, ``cascade.prepareFrame``, ``cascade.evalAtPoint``, ``cascade.resolveTargets``, ``cascade.stepInstance``, ``cascade.createDefaultDraft` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/CrowdEngine.luau` | 239 | 7733 | `crowd.getState``, ``crowd.applyState``, ``crowd.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Docs.luau` | 1924 | 73561 | `docs.render` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/DroneEngine.luau` | 362 | 12247 | `drones.getFormationNames``, ``drones.launchGrid``, ``drones.morphTo``, ``drones.returnHome``, ``drones.emergencyCut``, ``drones.setPyro``, ``drones.applyRemote``, ``drones.getState``, ``drones.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Editors.luau` | 6644 | 226145 | `editors.init``, ``editors.openLayoutEditor``, ``editors.openFixtureSelectionWizard``, ``editors.openGroupEditor``, ``editors.openFaderEditor``, ``editors.openPlaybackStoreModal``, ``editors.getLaserSelectionInfo``, ``editors.isLaserSelection``, ``editors.openLaserFrameEditor``, ``editors.openLaserPresetEditorModal``, ``editors.openLaserPresetPicker``, ``editors.openEffectPresetPicker` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Effects.luau` | 1740 | 61531 | `fx.init``, ``fx.isRunning``, ``fx.start``, ``fx.stop``, ``fx._finalizeStop``, ``fx.layerSelections``, ``fx.toggle``, ``fx.startHold``, ``fx.stopHold``, ``fx.toggleFade``, ``fx.startFlash``, ``fx.stopAll` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Encoders.luau` | 1674 | 58380 | `encoders.init``, ``encoders.mount``, ``obj.applyLocale``, ``obj.refresh` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Fixtures.luau` | 5338 | 175713 | `engine.init``, ``engine.setReducer``, ``engine.getFixtureFolder``, ``engine.rescanFixture``, ``engine.flushHoistOffsets``, ``engine.syncHoistOffsetFromServer``, ``engine.getFixtureCategory``, ``engine.getPyroGroups``, ``engine.getAvailableFixtures``, ``engine.getModulesForFixture``, ``engine.getUnits``, ``engine.getDistinctModels` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/FluxImporter.luau` | 885 | 31509 | `fluxImporter.init``, ``fluxImporter.findFluxRoot``, ``fluxImporter.scan``, ``fluxImporter.runImport``, ``fluxImporter.openImportModal` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/GraphEngine.luau` | 770 | 23615 | `graphEngine.init``, ``graphEngine.bakeLut``, ``graphEngine.evaluate``, ``graphEngine.openGraphEditor` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Keybinds.luau` | 966 | 29691 | `keybinds.init``, ``keybinds.getPalettes``, ``keybinds.openMainMenu``, ``keybinds.openPalettesMenu``, ``keybinds.openViewKeybinds``, ``keybinds.openBindModal``, ``keybinds.openFaderBindModal` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Locale.luau` | 1490 | 118148 | `locale.get``, ``locale.getCodes``, ``locale.set``, ``locale.t``, ``locale.tf` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/MacrosEngine.luau` | 533 | 20209 | `macros.init``, ``macros.isRunning``, ``macros.stop``, ``macros.run``, ``macros.runByName``, ``macros.openEditor` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Modals.luau` | 1923 | 59031 | `modals.setLinkedHosts``, ``modals.syncDisplayMode``, ``modals.init``, ``modals.newHost``, ``host._applyOverlayVisibility``, ``host:hasOpenModal``, ``host:getTopTitle``, ``host:closeTop``, ``host:closeAll``, ``host:openCustom``, ``host:openAlert``, ``host:openWait` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/NodeGraph.luau` | 1435 | 59534 | `nodeGraph.init``, ``nodeGraph.openEditor` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/PixelFrameEditor.luau` | 460 | 16076 | `pixelEditor.init``, ``pixelEditor.open` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/PoolPickers.luau` | 1435 | 52102 | `pickers.init``, ``pickers.openShapeDrawer``, ``pickers.openPyroSlotPicker``, ``pickers.openFireworkSlotPicker``, ``pickers.openGoboSlotPicker` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/ProTools.luau` | 1140 | 54411 | `proTools.init``, ``proTools.openAtmosphereModal``, ``proTools.openPatchSheet``, ``proTools.aimSelectionsAtPoint``, ``proTools.openAimModal``, ``proTools.autoBuildStarterShow``, ``proTools.openScreenLockModal``, ``proTools.openCommandPalette``, ``proTools.mountPerfHud``, ``proTools.openStudioAiBuilder` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/PyroEngine.luau` | 848 | 30182 | `pyro.getLaunchPoints``, ``pyro.stopChannel``, ``pyro.killAll``, ``pyro.setPyro``, ``pyro.launchFirework``, ``pyro.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Reducer.luau` | 365 | 10210 | `reducer.markLightDirty``, ``reducer.markAllDirty``, ``reducer.getStats``, ``reducer.isEnabled``, ``reducer.shutdown``, ``reducer.setEnabled``, ``reducer.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/SecurityAndCommands.luau` | 385 | 16186 | `sec.getLocalRank``, ``sec.applySecurityWalls``, ``sec.showBanner``, ``sec.execute``, ``sec.openManagementModal``, ``sec.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Shell.luau` | 3746 | 128629 | `controller.getActiveInstance``, ``controller.init``, ``controller.relayoutDock``, ``controller.getInstances``, ``controller.mountPanel``, ``ctrl.getActiveTabKey``, ``ctrl.getActiveTab``, ``ctrl.getActivePage``, ``ctrl.getActivePageIndex``, ``ctrl.applyLocale``, ``ctrl.setLoadingVisible``, ``ctrl.setCanvasScale` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/State.luau` | 1295 | 39236 | `shared.init``, ``shared.on``, ``shared.emit``, ``shared.sendAction``, ``shared.sendAddonAction``, ``shared.commitShowfile``, ``shared.commitShowfileOp``, ``shared.pushUndo``, ``shared.undoToCommand``, ``shared.undo``, ``shared.refreshMastersCache``, ``shared.getSpeedmasterState` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Steps.luau` | 361 | 10678 | `stepEngine.init``, ``stepEngine.getCumulativeTimes``, ``stepEngine.isRunning``, ``stepEngine.trigger``, ``stepEngine.stop``, ``stepEngine.stopAll``, ``stepEngine.update` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine.luau` | 39 | 1191 | `TD.newNetwork``, ``TD.listImplementedOperators``, ``TD.getRegistrySummary` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau` | 172 | 8409 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPBase.luau` | 41 | 1870 | `CHOPBase.new``, ``CHOPBase.first``, ``CHOPBase.biquadStep` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau` | 89 | 8536 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau` | 144 | 12891 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau` | 27 | 6451 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPBase.luau` | 31 | 2095 | `POPBase.new``, ``POPBase.clone``, ``POPBase.createPointCloudRenderer` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau` | 20 | 5611 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau` | 23 | 6115 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau` | 17 | 2873 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPBase.luau` | 55 | 2939 | `SOPBase.empty``, ``SOPBase.clone``, ``SOPBase.bounds``, ``SOPBase.createLiveMeshRenderer` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau` | 46 | 4798 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau` | 42 | 9942 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau` | 20 | 6016 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCHOP.luau` | 9 | 348 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDColors.luau` | 105 | 3266 | `TDColors.toColor3``, ``TDColors.getFamilyColor3``, ``TDColors.luminance``, ``TDColors.rgbToHsv``, ``TDColors.hsvToRgb``, ``TDColors.tonemapACES``, ``TDColors.srgbToLinear``, ``TDColors.linearToSrgb``, ``TDColors.gradeLevel` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau` | 287 | 13247 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCore.luau` | 234 | 8081 | `TDCore.registerOperator``, ``TDCore.getOperatorDef``, ``TDCore.listRegisteredOperators``, ``OpMT:par``, ``OpMT:setPar``, ``OpMT:bindPar``, ``OpMT:unbindPar``, ``OpMT:bindExpr``, ``OpMT:connectInput``, ``OpMT:getInput``, ``OpMT:markDirty``, ``OpMT:cook` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau` | 221 | 8927 | `TDDAT.fromTable``, ``TDDAT.fromText` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau` | 80 | 5297 | `TDMAT.applyStageColorGrade` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDOperatorRegistry.luau` | 28 | 1317 | `TDOperatorRegistry.getByFamily` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDPalettePresets.luau` | 171 | 9294 | `Presets.getById` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDParallel.luau` | 44 | 1658 | `TDParallel.partitionRows``, ``TDParallel.runBandKernel``, ``TDParallel.createActorPool` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDPOP.luau` | 8 | 302 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDSOP.luau` | 8 | 299 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDTOP.luau` | 10 | 433 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPBase.luau` | 183 | 7645 | `TOPBase.alloc``, ``TOPBase.clampByte``, ``TOPBase.smoothstep``, ``TOPBase.sample``, ``TOPBase.cellular2D``, ``TOPBase.boxBlur``, ``TOPBase.convolve3x3``, ``TOPBase.createRobloxDisplayTarget` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau` | 270 | 15787 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau` | 114 | 7436 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau` | 236 | 14161 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau` | 372 | 19497 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau` | 171 | 10373 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau` | 436 | 19745 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDParallelWorker.client.luau` | 81 | 2382 | (data / presets / bootstrap) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDRuntime.luau` | 820 | 29374 | `tdRuntime.getEngine``, ``tdRuntime.compileGraph``, ``tdRuntime.stop``, ``tdRuntime.stopAll``, ``tdRuntime.isTDGraph``, ``tdRuntime.isPlaying``, ``tdRuntime.play``, ``tdRuntime.createPreviewRunner``, ``tdRuntime.applyRemote``, ``tdRuntime.init` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Timecode.luau` | 478 | 14697 | `timecode.init``, ``timecode.start``, ``timecode.pause``, ``timecode.stop``, ``timecode.toggle``, ``timecode.seek``, ``timecode.updateTimelineData``, ``timecode.getState``, ``timecode.isPlaying``, ``timecode.stopAll``, ``timecode.step` |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Window.luau` | 7144 | 270705 | `windowMod.init``, ``windowMod.render` |
| `src/Stages/Main/Runtime/ServerHost.luau` | 2996 | 106182 | `server.start` |
| **Total (91 files)** | **71352** | **3365600** | |
