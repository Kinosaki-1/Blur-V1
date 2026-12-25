# Blur v1: Complete Operator, Architecture & Reference Manual

**Version:** `1.0.0`
**License:** GNU General Public License v3.0 (GPL-3.0)
**Copyright:** (C) 2026 Kinosaki (Kinosaki-1)
**Repository:** https://github.com/Kinosaki-1/Blur-V1

Every system, constant, API, priority rule, window type, command, preset, and node operator in this manual is verified directly against the exported Luau source code under `src/` (91 files, ~63,000 lines).

---

## Table of Contents

1. [System Overview & Architecture](#1-system-overview--architecture)
2. [Quick Setup & Configuration (`Settings.luau`)](#2-quick-setup--configuration-settingsluau)
3. [Stage Rigging, `use` Folder Contract & Auto-Detection](#3-stage-rigging-use-folder-contract--auto-detection)
4. [Console UI, 16x8 Grid, Themes, Popups & Localization](#4-console-ui-16x8-grid-themes-popups--localization)
5. [Programmer, Selections, `Blurtricks`, Encoders & Priority Arbitration](#5-programmer-selections-blurtricks-encoders--priority-arbitration)
6. [Faders, Masters, Speedmasters, Playbacks & Cue Stacks](#6-faders-masters-speedmasters-playbacks--cue-stacks)
7. [Effects, 3D Cascading, Pixel Frames & Steps (ADSR + MIB)](#7-effects-3d-cascading-pixel-frames--steps-adsr--mib)
8. [Timecode Timeline & Live Show Recorder](#8-timecode-timeline--live-show-recorder)
9. [Lasers, Gobos & Beam Textures](#9-lasers-gobos--beam-textures)
10. [Visual Node Engine (`TDEngine`), `TDRuntime` & Display Projection Mapping](#10-visual-node-engine-tdengine-tdruntime--display-projection-mapping)
11. [Audio Engine, Speakers & Audio-Reactive Lighting](#11-audio-engine-speakers--audio-reactive-lighting)
12. [Stage Hardware: Hoists, Pyro, Fireworks, OmegaFX, Drones, Cams & Crowd](#12-stage-hardware-hoists-pyro-fireworks-omegafx-drones-cams--crowd)
13. [Macros, Show Commands (`;`), Roles & `Rig.security`](#13-macros-show-commands--roles--rigsecurity)
14. [Persistence, DataStore Limits, Flux Importer & Diagnostics](#14-persistence-datastore-limits-flux-importer--diagnostics)
15. [Worked End-to-End Live Show Examples](#15-worked-end-to-end-live-show-examples)
16. [Known Code Gaps & Release Notes (v1.0.0)](#16-known-code-gaps--release-notes-v100)
17. [Appendix A: Complete 513-Operator Node Reference (`TDEngine`)](#17-appendix-a-complete-513-operator-node-reference-tdengine)
18. [Appendix B: Complete 150 Built-in Laser Presets](#18-appendix-b-complete-150-built-in-laser-presets)
19. [Appendix C: Complete 91-File Source Code Inventory](#19-appendix-c-complete-91-file-source-code-inventory)

---

## 1. System Overview & Architecture

Blur v1 is a free, unobfuscated, open-source virtual stage lighting, laser, visual, audio, pyro, firework, drone, hoist, crowd-sync, and broadcast-camera show-control suite for Roblox Studio.

### 1.1 High-Level Data Flow

```text
User Input (Console SurfaceGui/ScreenGui, Encoders, Faders, Keybinds, Chat ';', Timecode, Audio)
        |
        v
Client State & Engines (Stages/Main/Runtime/ConsoleApp/Modules/*)
  - State.luau (shared state, tabs, pages, pools, undo stack, speedmasters, master cache)
  - Fixtures.luau (12-tier priority arbitration, DMX-style attributes, beams, lasers)
  - Effects.luau / Cascade3DEngine.luau / Steps.luau / Timecode.luau
  - TDRuntime.luau + TDEngine/* (513 node operators -> EditableImage -> LED displays)
  - AudioEngine.luau / PyroEngine.luau / DroneEngine.luau / CamsEngine.luau / CrowdEngine.luau
        |
        v  (kitFolder.Net remotes + throttled sync)
Server Authority (Stages/Main/Runtime/ServerHost.luau)
  - Role checks, showfile DataStore persistence (4 MB / 50-char guards), history snapshots
  - Hoist Heartbeat physics loop (RopeConstraint offsets + homing)
  - Server-side commands (;announce, ;kick, ;bring, ;tp, ;respawn, ;god, ;speed)
  - Broadcast fan-out to all connected clients (addonState, blackout, bpm, fader, hoist)
        |
        v
Stage Output (Workspace.Blur.Stages.Main.Rig.*)
  - Fixtures, pixels (optionally batched by Reducer.luau), lasers, displays, speakers,
    hoists, pyro emitters, firework launchers, drone swarms, cameras, security walls,
    and player Backpack crowd glowstick Tools
```

### 1.2 Boot Sequence (`Core/Bootstrap.server.luau`)

When Play starts on the server:

1. Sets `SoundService.DefaultListenerLocation = Enum.ListenerLocation.Character` so spatial stage speakers attenuate from the player's avatar.
2. Checks `workspace.StreamingEnabled`. When enabled, sets `ModelStreamingMode = Enum.ModelStreamingMode.Persistent` on every `Model` under each stage's `Rig` folder so distant fixtures, hoists, and displays never stream out mid-show.
3. Hides physical camera placeholder models under `Rig.cams` (`Transparency = 1`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, disables Decals/Textures/SurfaceGuis/BillboardGuis inside `Rig.cams`).
4. Strips any stale `BlurStage_*` / `BlurApp_*` tags, then tags each stage folder (`BlurStage_1`, `BlurStage_2`, ...) and its client app (`BlurApp_1`, `BlurApp_2`, ...).
5. Spawns `require(entry.folder.Runtime.ServerHost).start(version, index)` for each stage folder inside `Workspace.Blur.Stages`.

### 1.3 Runtime Update Loops

| Module | Roblox Event | Responsibility |
| :--- | :--- | :--- |
| `ServerHost.luau` | `RunService.Heartbeat` | Advances active hoist raises/lowers, homing interpolations, and periodic hoist/flicker sync |
| `Effects.luau` | `RunService.RenderStepped` | Steps active waveform effects, pixel frame animations, laser presets/frames, and `cascade3d` effects |
| `Steps.luau` | `RunService.RenderStepped` | Advances timed ADSR step sequences (`wait -> attack -> dwell -> decay -> revert`) and `MIB` pre-moves |
| `TDRuntime.luau` | Client loop | Cooks connected `TDEngine` node networks, writes output pixels into `EditableImage`, maps UV slices across LED panels |
| `CamsEngine.luau` | Client camera loop | Smoothly damps/interpolates `CurrentCamera` between camera cues and restores camera on exit or `CharacterAdded` |
| `SecurityAndCommands.luau` | `RenderStepped` / `Stepped` | Drives `;fly` (`BodyVelocity`) and `;noclip` collision overrides when toggled on |

### 1.4 Client/Server Communication (`kitFolder.Net`)

`ServerHost.luau` binds `local remotes = kitFolder.Net` and handles two primary classes of messages:

- **Showfile / Store actions:** `save`, `quickSave`, `switchShowfile`, `deleteShowfile`, `listShowfiles`, `exportShowfile`, `importShowfile`, `clearShowData`, `listHistory`, `restoreHistory`, `toggleAutosave`, `setAutosaveInterval`, `loadTDCache`, `saveTDCache`, `inspectFlux`, `setRole`.
- **Live Stage / Addon actions:** `blackout`, `bpm`, `raise`, `lower`, `stop`, `lock`, `unlock`, `view`, `restorePreset`, `restoreSaved`, `fx`, `fireworks`, plus `addonState` systems: `audio`, `beamTexture`, `command`, `drones`, `firework`, `fireworks`, `gif`, `laser`, `pyro`, `settings`, `tdvisual`.

---

## 2. Quick Setup & Configuration (`Settings.luau`)

User-editable configuration lives strictly at `Workspace.Blur.Stages.Main.Config.Settings` (`src/Stages/Main/Config/Settings.luau`) so future core updates never overwrite your access lists, stage name, or options.

### 2.1 Quick Setup Checklist

1. Place the `Blur` kit model directly in `Workspace`.
2. Open `Workspace.Blur.Stages.Main.Config.Settings` and adjust authentication, roles, beams, reducer, and showfile name.
3. Place numbered fixture models inside `Workspace.Blur.Stages.Main.Rig` (`main`, `hoist`, `pyro`, `fireworks`, `cams`, `speakers`, `drones`, `security`).
4. Enable **Game Settings > Security > Enable Studio Access to API Services** if you want DataStore showfile saves to persist across Studio playtests.
5. Press **Play (F5)**, wait for the boot circle animation, see your headshot welcome screen, and click anywhere on the console panel to open the workspace.

### 2.2 Every `Settings.luau` Option

| Constant / Field | Default | Allowed Values / Range | What It Controls |
| :--- | :--- | :--- | :--- |
| `Version` | `"1.0.0"` | Semver string | Kit version identifier |
| `AUTH_METHODS` | `{ "users" }` | Array of `"public"`, `"users"`, `"group"`, `"gamepass"`, `"asset"` | Who may open/operate the console (multiple methods combine) |
| `ALLOWED_USERS` | `{ "Player1", "johangothisidbanned" }` | Usernames or numeric `UserId`s | Whitelisted operators when `"users"` is active |
| `HARDCODED_ROLES` | `{ ["johangothisidbanned"] = Full Control }` | Built-in string or `{ role, fullControl, isOwner, scopes, can }` table | Grants role permissions (also auto-whitelists under `"users"`) |
| `GROUP_ID` | `0` | Roblox Group ID | Group checked when `"group"` is in `AUTH_METHODS` |
| `GROUP_MIN_RANK` | `0` | `0..255` | Minimum group rank for access |
| `GAMEPASS_ID` | `0` | Gamepass ID | Gamepass checked when `"gamepass"` is active |
| `ASSET_ID` | `0` | Asset/Shirt/Model ID | Owned asset checked when `"asset"` is active |
| `KICK_ON_TAMPER` | `true` | `boolean` | Kicks players who fire protected admin remotes without permission |
| `SHOW_NAME` | `"Show"` | String (truncated to 50 chars for DataStore key) | Primary DataStore key for this stage's showfile |
| `SHOW_AUTOSAVE` | `false` | `boolean` | Enables periodic autosaving on the server |
| `SHOW_EDITORS` | `{ "Player1", "johangothisidbanned" }` | Usernames or `UserId`s | Who can save/switch/delete showfiles |
| `ENABLE_BEAMS` | `true` | `boolean` | Toggles volumetric beam rendering on fixtures |
| `INDIVIDUAL_RAYCAST` | `false` | `boolean` | Per-fixture raycast beam occlusion (heavier GPU/CPU cost) |
| `ENABLE_REDUCER` | `true` | `boolean` | Batches dense pixel `SpotLight`s via `Reducer.luau` (also toggleable in About) |
| `WALLPAPER_ASSET` | `""` | `rbxassetid://...` or empty | Optional background wallpaper for the console canvas |
| `WALLPAPER_TRANSPARENCY` | `0.65` | `0..1` | Transparency of the wallpaper behind UI windows |
| `START_DOCKED` | `false` | `boolean` | Opens console docked to 2D `ScreenGui` on boot instead of 3D panel |
| `DEFAULT_LOCALE` | `"en"` | 11 supported codes (see Section 4.4) | Initial console UI language |

### 2.3 Built-in `HARDCODED_ROLES` Preset Strings

| Role String | Access Scope |
| :--- | :--- |
| `"Full Control"` | Everything enabled |
| `"Lighting Op"` | Lights + Blackout + Layout + Record |
| `"Laser Op"` | Lasers + Layout + Record |
| `"Display / VJ"` | Displays / Visuals + Layout |
| `"Pyro Tech"` | Pyro + Fireworks + Hoists + Layout |
| `"Broadcast / Director"` | Cams + Layout |

Custom role example inside `HARDCODED_ROLES`:

```lua
["StageTechName"] = {
    role = "Custom Tech",
    fullControl = false,
    scopes = { lights = true, lasers = false, display = true, hoists = false, pyro = false, cams = true },
    can    = { manageWhitelist = false, changeClock = false, blackout = true, editLayout = true, showfile = false, record = false },
}
```

> **Note:** The Roblox place/server owner always receives Full Control automatically. Also note that `Settings.luau`'s Luau type alias `LocaleCode` currently lists `"en" | "es" | "fr" | "de" | "pt"`, whereas `Locale.luau` supports all **11** languages listed in Section 4.4.

---

## 3. Stage Rigging, `use` Folder Contract & Auto-Detection

Blur inspects numbered models inside `Workspace.Blur.Stages.Main.Rig` using `Core/FixtureSpecs.luau` (934 lines).

### 3.1 Canonical `Rig` Folder Layout

```text
Workspace.Blur.Stages.Main.Rig/
  main/             # Lighting fixtures, pixel bars, strobes, lasers, displays
    profile/1, 2, ...
    wash/1, 2, ...
    par/1, 2, ...
    laser/1, 2, ...
    display/1, 2, ...
    atomic/1, ...
    jdc1/1, ...
    magic blade/1, ...
    magic panel/1, ...
  hoist/            # Chain hoists with RopeConstraint rigs (1, 2, ...)
  pyro/             # Category folders (Co2, Flames, Sparks, Geyser, Haze, Confetti, Fan) -> 1, 2, ...
  fireworks/        # Category folders (Cakes, Mortars, Fountains, Towers) -> 1, 2, ...
  cams/             # Named broadcast camera placeholders (auto-hidden at boot)
  speakers/         # Spatial audio speaker models (1, 2, ...)
  drones/           # Drone swarm units (1, 2, ...) + Positions.luau
  security/         # Invisible BaseParts acting as rank-gated collision/privacy barriers
```

### 3.2 How the `use` Folder Contract Works

Each fixture model separates **visual casing** (any decorative meshes/parts or `model/` folder) from **controllable parts** inside a `use/` folder:

- **Lamp / Light / Beam:** `use/lamp`, `use/lamp/light`, `use/lamp/beam`, or for dual-mode profiles: `use/lamps/beam`, `use/lamps/beam/light`, `use/lamps/beam/beam`, `use/lamps/gobo`, `use/lamps/gobo/light`, `use/lamps/gobo/beams`.
- **Motors:** `use/pan` (or `use/motors/pan`), `use/tilt` (or `use/motors/tilt`), `use/spin` (or `use/motors/spin`).
- **Pixels:** `use/pixels/1/*` (primary strip/cells), `use/pixels/2/*` (secondary row, e.g. tilting bar LEDs), `use/pixels/3/*`.
- **Pyro & Fireworks:** `use/emitter` (or `emitter1`, `emitter2`, ... or `particle`) holding `ParticleEmitter`s and optional `Sound`s. `PyroEngine.luau` checks `use/emitter*`, `use/particle`, or fallback `source`/`emitter` directly under the unit.

### 3.3 Built-in `FixtureSpecs.luau` Helper Profiles

| Helper / Category | Registered Model Names | Key Attributes & Ranges |
| :--- | :--- | :--- |
| `makeProfileDef` | `profile`, `bad boy`, `mac viper profile`, `MAC_Viper_XIP_Roblox`, `Martin MAC Viper Profile`, `Maverick Silens 2X Profile`, `Maverick Storm 4 Profile`, `Ayrton Cobra`, `Robe MegaPointe`, `rush mh 7`, `sl-600`, `Profile Big asss ` | `dim`, `shutter`, `color`, `wheel` (`beam`/`gobo`), `iris` (`5..100`, def `100`), `gobo` (`0..15`, def `0`), `gobo spin` (`-100..100`, def `0`), `zoom` (def `25`, light `2.2..45`, beam `4.6..146.4`), `pan` (`-270..270`), `tilt` (`-125..125`), `spin` (def `-90`) |
| `makeWashDef` | `wash`, `mac aura xb`, `rush mh 6`, `Ilumipod_ML_Roblox` | `dim`, `shutter`, `color`, `zoom` (def `50`, light `12..52`, beam `15..80`), `pan` (`-270..270`), `tilt` (`-115..115`) |
| `makeParDef` | `par`, `freedom par`, `z100` | `dim`, `shutter`, `color` |
| `makePixelBarDef` | `blinder`, `blinder 1/2/4/8`, `color force`, `color force 12/48`, `colorsun`, `line`, `line 2/4/8`, `patt`, `shocker 2/4` | Whole unit (`main`) + per-cell (`use/pixels/1`): `dim`, `shutter`, `color` |
| `makeTiltPixelDef` | `tilt pixel`, `GLP_X4_Bar_20_Roblox` | `main.tilt` (`use/tilt` or `use/motors/tilt`) + `cell` (`use/pixels/2`) `dim`, `shutter`, `color` |
| `makeStaticPixel` | `Astera Helios` | Static pixel tube attributes |
| Direct Specs | `atomic`, `jdc1`, `q7`, `magic blade`, `magic panel`, `follow spotlight`, `display`, `laser`, `hoist`, `pyro`, `fireworks`, `drones`, `speakers` | Specialized attribute and multi-module mappings |
| Modular Imported Specs | `Beam Bar 8`, `Beam Spot`, `Par Classic`, `LED Line`, `Pixel Bar 3Cell`, `Pixel Bar 4Cell`, `Pixel Bar 6Cell`, `Pixel Bar 8Cell`, `Pixel Bar 10Cell`, `Pixel Bar 12Cell`, `Pixel Bar 16Cell` | `use/pixels/1/*` or `use/pixels/2/*`, `use/lamp`, or `use/1` |

### 3.4 Automatic Light Batching (`Modules/Reducer.luau`)

Dense pixel fixtures (e.g., 16-cell bars or matrices) can exceed Roblox's local light budget if every cell drives an individual `SpotLight`. When `ENABLE_REDUCER = true`, `Reducer.luau` tracks dirty lights via `markLightDirty` / `markAllDirty`, batches neighboring lights smoothly, and exposes `getStats`, `isEnabled`, and `setEnabled(bool)` (toggleable live from the console's About panel).

---

## 4. Console UI, 16x8 Grid, Themes, Popups & Localization

### 4.1 Workspace Grid & Navigation (`Canvas.luau`, `Shell.luau`, `Window.luau`)

- The console arranges modular windows on a **16x8 tile grid** per **Page**, grouped inside **Tabs** (`showfile.tabs`, `showfile.tabsOrder`).
- **Pre-boot state:** Plain black panel showing bold `BLUR`.
- **Boot animation:** Rotating circular loader expands cleanly into a rounded rectangular welcome card with the player's **headshot** and welcome text. Clicking anywhere reveals the main navigation bar and active page.
- **Display scaling & docking:** Supports both in-world 3D `SurfaceGui` desk operation and docked 2D `ScreenGui` mode (`START_DOCKED`).
- **Truncation:** Long tab/page/window names truncate cleanly with ellipsis and reveal full names on hover.

### 4.2 Complete Catalog of Console Window Types (`Window.luau`)

| Category | Window Kind IDs | What They Hold / Control |
| :--- | :--- | :--- |
| **Selection & Fixtures** | `group`, `blurtricks` / `matricks`, `fixtureSheet`, `follow` | Saved fixture groups, selection slicing/order/phase tricks, live priority sheet, player/target follow |
| **Programmer Attributes** | `intensity`, `color`, `spectrum`, `position`, `iris`, `gobo`, `texture` | Dimmer presets, RGB/HSV presets, color wheel, Pan/Tilt snapshots, Iris/Zoom, Gobo slots/spin, Beam textures |
| **Effects & Timing** | `effect`, `step`, `fader`, `playback`, `bpm`, `clock`, `timecode`, `macros`, `commands` | Multi-layer FX pools, ADSR step pools, assignable faders, cue stacks/playbacks, Speedmasters, clock, timeline, macros, command bar |
| **Lasers** | `laserPreset`, `laserLC`, `laserFrames`, `quickLaser` | 150 built-in presets, live control, 12-beam frame editor, rapid laser triggers |
| **Visuals & Node Graph** | `gif`, `pixelFrames`, `cascade3d`, `DisplayGroup`, `GifSource`, `ShapeDecal`, `Composite`, `Transform`, `Level` | GIF/texture player, frame-by-frame LED pixel animations, 3D spatial ripple cascades, display projection groups & visual nodes |
| **Audio** | `songs`, `audio`, `filter`, `AudioAnalyze`, `AudioTrigger` | Song library, song player, EQ/zone mixer, live loudness/FFT filter & trigger nodes |
| **Hardware & Crowd** | `hoist`, `pyro`, `firework`, `drones`, `cams`, `crowd` | Hoist controls, pyro pads, firework/OmegaFX launcher, drone lifecycle strip, broadcast cam switcher, crowd glowstick controller |

### 4.3 Theme (`Core/Theme.luau`) & Popups (`Modules/Modals.luau`)

- **Palette:** Monochrome dark UI (`Void` `0,0,0`, `Surface` `28,28,30`, `Tile` `44,44,46`, `TileHover` `58,58,60`, `TileActive` `72,72,74`, `Stroke` `72,72,76`, `StrokeBright` `242,242,247`, status accents: `Amber` `255,159,10`, `Red` `255,69,58`, `Green` `48,209,88`, `Yellow` `255,214,10`).
- **Fonts:** `BuilderSans` (Regular, Medium, SemiBold, Bold, Italic, BoldItalic) and `RobotoMono` (Medium, Bold).
- **Corner Radii:** `sm=10`, `md=14`, `lg=18`, `xl=24`, `pill=999`.
- **Outside-Click Dismissal:** `Modals.luau` mounts `outsideCloseCatcher` with a `0.08s` same-frame guard so the click that opens a popup never immediately closes it. Both left-click and right-click outside dismiss transient popups cleanly.

### 4.4 Localization (11 Languages, `Modules/Locale.luau`)

Each player can switch UI language live on their own client without affecting other operators:

| Code | Language | Code | Language |
| :--- | :--- | :--- | :--- |
| `en` | English | `pt` | Português |
| `es` | Español | `de` | Deutsch |
| `ru` | Русский | `tr` | Türkçe |
| `hi` | हिन्दी | `id` | Bahasa Indonesia |
| `ro` | Română | `nl` | Nederlands |
| `zh` | 中文 | | |

---

## 5. Programmer, Selections, `Blurtricks`, Encoders & Priority Arbitration

### 5.1 Selections & `Blurtricks` (`Fixtures.luau`)

Selections live in `shared.selections` as tables referencing `{ fixture = <typeName>, module = <moduleName>, all = true }` or specific unit indices/IDs (stamped by `stampFixtureIdsOnSelections`).

`engine.applyMatricksToUnits(unitsList, matricks)` transforms selection ordering before effects, sweeps, or presets apply:
- `order`: `'normal'`, `'reverse'`, or `'shuffle'` (seeded deterministically with `Random.new(shuffleSeed or 1042)`).
- Grouping controls for `Odd` / `Even`, `Blocks`, `Wings`, and spatial phase spread (`X`, `Y`, `Z`, `Radial`).

### 5.2 Encoders (`Modules/Encoders.luau`)

Encoders mutate attributes on the current `shared.selections` using `engine.setAttrOnSelections(sels, attr, value, mode, sync)`.
- Common attributes: `dim` (`0..100`), `shutter` (`0..100`, where `100` = Open), `color` (RGB/HSV), `pan`, `tilt`, `spin`, `zoom`, `iris`, `gobo`, `gobo spin`, `wheel` (`beam` or `gobo`).
- **Fine mode** scales drag sensitivity (e.g., `0.2`) for smooth aiming.
- **`Def`** resets an attribute to `engine.getDefaultAttrValue(attr)`.
- **`Locate`** (`engine.locateSelections`) brings selected fixtures to bright white open shutter upright for quick testing.
- **`Oops` / Undo:** `shared.pushUndo`, `shared.undo()`, and `shared.undoToCommand()` track reversible programmer actions.
- **Blind Mode:** `engine.setBlindMode(bool)` lets you prepare edits in the programmer without changing live output until released or stored.
- **Park / Stomp / Freeze:**
  - `parkSelections` locks selected attributes at their exact value above everything else (even Blackout!).
  - `stompSelections` overrides active Effects on selected attributes without killing the effect for other fixtures.
  - `Freeze` pins active programmer overrides above Effects and Playbacks.

### 5.3 Exact 12-Tier Priority Arbitration (`Fixtures.luau:getEffectiveValueWithSource`)

Whenever any fixture refreshes or the Live Fixture Sheet inspects a channel, Blur evaluates sources strictly in this top-to-bottom order (first match wins):

| Priority | Badge | Source Label | Winning Condition |
| :---: | :---: | :--- | :--- |
| 1 | `PK` | `Parked` | `unit.parked[attr] ~= nil` (overrides everything including Blackout) |
| 2 | `BLK` | `Blackout` | `shared.blackout == true` and `attr == 'dim'` (forces `0`) |
| 3 | `HLT` | `Highlight` | `unit.highlightOn == true` and `attr == 'dim'` or `'shutter'` (forces `100`) |
| 4 | `FLW` | `Follow` | `unit.followOverride[attr] ~= nil` |
| 5 | `SUP` | `Super PB` | `pbTier == 4` and `unit.pbVal[attr] ~= nil` |
| 6 | `PRG` | `Freeze` / `Blind+Freeze` | `unit.progOverride[attr] == true` and `shared.freezeMode == true` |
| 7 | `STM` | `Stomped` | `unit.stompAttr[attr] == true` (beats running Effects!) |
| 8 | `FX` | `Effect` | `unit.fxAbs[attr] ~= nil` or `math.abs(unit.fxRel[attr]) > 0.001` |
| 9 | `PB` | `High PB` | `pbTier == 3` and `unit.pbVal[attr] ~= nil` |
| 10 | `STP` | `Step` | `unit.stepVal[attr] ~= nil` |
| 11 | `PB` | `Playback` | `pbTier > 0` and `unit.pbVal[attr] ~= nil` and `not hasProg` |
| 12 | `PRG` | `Programmer` / `Blind` | `unit.progOverride[attr] == true` |
| 13 | `BASE` | `Base` | Fallback stored base attribute value |

> **Why this matters during a live show:** If a moving head won't respond to your Effect, open the Live Fixture Sheet and read its badge. If it shows `PK`, it is Parked. If it shows `STM`, it was Stomped. If it shows `BLK`, Blackout is on. If it shows `SUP`, a Super Playback owns it.

---

## 6. Faders, Masters, Speedmasters, Playbacks & Cue Stacks

### 6.1 How Faders Work (`State.luau`, `Window.luau`, `Keybinds.luau`)

Each fader slot inside a `fader` window stores its normalized position (`0..1` mapped to `0..100` readout) in `shared.faderValues[faderKey]` and broadcasts changes through `shared.sendAction`.

Faders can bind to:
- **Grand Master / Group Masters / Type Masters** (`shared.masterCache`, `shared.groupMasters`, `shared.typeMasters`, queried via `getMasterScalar`).
- **Effect Size / Speed / Progress** (including `3D Cascading` progress fader!).
- **Playback Level** (controls fade/dim intensity of a stored look or cue stack).
- **Temp Fader** (`faderMode == 'temp'`: fades in while held/raised and releases cleanly back to underlying state when brought to 0).
- **Speedmasters** (`shared.speedStates`, `getSpeedmasterState`, `getSpeedmasterEffectiveBpm`, `tapSpeedmaster`, `setSpeedmasterControl` for Tap Tempo, `x2`, `/2`, Pause/Resume).
- **Audio / Zone Gains** (via `AudioEngine.setZoneGain` and mixer faders).
- **Crowd Glowstick Width / Brightness** and **Laser Master / Size / Speed**.

Every fader can also be bound to keyboard keys via `Keybinds.openFaderBindModal`.

### 6.2 Playbacks & Cue Stacks (`Fixtures.luau`)

- `engine.captureLiveLook()` snapshots the active look (or programmer values).
- `engine.releaseCapturedLookFromProgrammer()` clears programmer overrides after storing so the newly saved Playback immediately owns the stage cleanly.
- `engine.triggerPlaybackFade()` smoothly fades Playback intensity/attributes over the configured fade time.
- **Cue Stacks:** `cueStackStoreCue`, `cueStackLoad`, and `cueStackGo` manage multi-cue sequences with triggers (Go, Time, Sound with cooldown tracked in `shared.cueSoundLastAt`), fade/delay timings, and Flash (`FL`) buttons (press = full instant override, release = restores previous level).
- **Recipes:** `engine.evaluateRecipesToLook()` computes reusable preset-based looks dynamically across groups so updating a color/position preset updates every referencing cue.

---

## 7. Effects, 3D Cascading, Pixel Frames & Steps (ADSR + MIB)

### 7.1 Multi-Layer Waveform Effects (`Modules/Effects.luau`)

`Effects.luau` runs on `RenderStepped` and dispatches 4 distinct effect `kind`s:

1. **Standard Waveform Effects (`layers`):**
   - Built-in waveform icons (`Core/Theme.luau` `Icons.forms`): `flat+`, `flat-`, `bump`, `cosine`, `phase 1`, `phase 2`, `phase 3`, `pwm`, `ramp-`, `ramp+`, `ramp`, `sine`, `swing` (plus custom bezier curves & `random` = 16 wave shapes total).
   - Multi-layer stacking per attribute (`dim`, `pan`, `tilt`, `color`, `zoom`, `iris`, `gobo`, etc.).
   - Spatial phase spread across `X`, `Y`, `Z`, or `Radial` fixture coordinates.
   - Sync modes: free Hz, BPM, Speedmaster, or live **Audio bands** (`sub`, `mid`, `peak`, `master`).
2. **Pixel Frame-by-Frame (`kind = 'pixelFrames'`, `PixelFrameEditor.luau`):**
   - Grid-based frame animation editor targeting LED bars/matrices with per-frame colors, FPS, loop toggle, and **Group Repeat** to mirror patterns across multiple bars.
3. **Laser Effects (`kind = 'laserPreset' | 'laserFrames' | 'quickLaser'`):**
   - Plays decoded 15-slot preset chunks or custom 12-beam frame sequences.
   - Automatically handles `solo` arbitration so non-toggle laser slots cleanly take over overlapping laser beams via `resolveLaserBeamUnits`.
4. **3D Cascading (`kind = 'cascade3d'`, `Cascade3DEngine.luau`, `Cascade3DEditor.luau`):**
   - Places 3D emitter volumes in stage space (`getEmitterCFrame`, `shapeDistance`).
   - Evaluates a continuous color/intensity ramp (`sampleRamp`, `evalAtPoint`) based on every fixture's real 3D world distance from the expanding wave/shell, supporting both live auto-sweep and manual `Progress` fader scrubbing.

### 7.2 Timed ADSR Steps & Move In Black (`Modules/Steps.luau`)

Each Step entry runs an exact **ADSR envelope**:

```text
wait -> attack (ramp up) -> dwell (hold) -> decay (ramp down) -> revert (optional release)
```

- **Key functions:** `getCumulativeTimes(entries)`, `trigger(key, stepData, sync)`, `stop(key)`, `stopAll()`, `isRunning(key)`, `update(dt)`.
- **Ownership safety:** Multiple overlapping Steps track touched `(unit, attr)` channels in `run.touched`; stopping one Step only clears a channel if no other active Step still owns it.
- **Move In Black (`mibEnabled = true`):** Pre-moves moving heads' Pan/Tilt/Optics to the upcoming cue's position while their dimmer is at `0%` so fixtures never sweep wildly across the stage while turning on.

---

## 8. Timecode Timeline & Live Show Recorder

`Modules/Timecode.luau` (478 lines) powers multi-track timeline shows locked to exact timestamps:

- **API:** `start`, `pause`, `stop`, `toggle`, `seek`, `updateTimelineData`, `getState`, `isPlaying`, `stopAll`, `step`.
- **Clip Slot Resolution:** Looks up clips reliably via `clip.slotPath`, fallback `clip.slotLoc` (`tab`, `page`, `winId`, `sk`), or regex match on `winId.sk`.
- **Runtime Keys:** Each playing clip gets a unique key ``__tc:{tlKey}:{trackId}:{clipId}`` so overlapping clips on different tracks never collide.
- **Clean Deactivation:** When a clip ends or Stop is clicked:
  - `effect` clips call `effectEngine.stop(rKey, false)`.
  - `step` clips call `stepEngine.stop(rKey, false)`.
  - `intensity` clips reset `dim` to `0`.
  - `iris` clips reset `iris` to `100`.
  - `gobo` clips reset `gobo`, `wheel`, and `gobo spin` to `0`.
  - `attr` clips release/reset the stored attribute.
- **UI Note:** Clicking a palette item adds it directly to the timeline lane cleanly (use click-to-add when building timelines).

---

## 9. Lasers, Gobos & Beam Textures

### 9.1 Laser Preset Engine (`Core/LaserPresetCatalog.luau`)

- **150 built-in presets** stored across `Core/LaserPresets/Chunk_1.luau`..`Chunk_4.luau` with metadata in `meta.luau`.
- **12 categories:** `wave` (20), `advanced` (15), `pattern` (15), `celebration` (12), `color` (12), `geometric` (12), `motion` (12), `transition` (12), `ambient` (12), `rhythm` (10), `theatrical` (10), `chase` (8).
- **Compact Frame Encoding:** Each preset stores `fps` (`1..60`), `loop`, `fc` (full color), `fw` (full width), semicolon-separated frame lines `f`, and pipe-separated position lines `p`. Each beam token supports:
  - `0` (off), `1` (full on), `n<0..1>` (normalized intensity)
  - Colon tokens: `t<trans>`, `e<emission>`, `w<width 0.01..20>`, `c<rrggbb>`, `p<pan 0..255>`, `l<tilt 0..255>`.
- **Automatic Resampling:** Presets encode **15 source slots**. `sampleFrameSlot` linearly interpolates visibility, emission, width, color, pan, and tilt cleanly to any fixture beam count (including the **12-beam** Frame Editor output from `toFrameEditorData`).

### 9.2 Laser Rendering (`Fixtures.luau`)

- Uses pooled Roblox `Beam` instances with `FaceCamera` support and **`rays`**, **`sheet`**, and **`hybrid`** modes.
- **Beam Textures:** `Core/AddonCatalog.luau` ships **172** `rbxassetid://` texture references across `laserTextures` and built-in visual catalogs.
- **Known Limitation:** `Fixtures.luau` raycasts do not currently exclude `Rig.security` barrier parts explicitly.

### 9.3 Gobos

- Profile fixtures support `wheel` (`beam` or `gobo` mode), `gobo` (`0..15`), `gobo spin` (`-100..100`), `iris` (`5..100`), and `zoom` (default `25`).
- `Fixtures.setCustomGoboOnSelections` / `getSelectionCustomGobo` assign custom gobo textures/drawings directly to selected fixtures.

---

## 10. Visual Node Engine (`TDEngine`), `TDRuntime` & Display Projection Mapping

Blur v1 embeds a complete **TouchDesigner-inspired 7-family procedural visual node engine** running with `--!native` Luau compilation.

### 10.1 How the Cook Graph Works (`TDCore.luau`)

- Every node belongs to one of 7 families: `COMP`, `TOP`, `CHOP`, `SOP`, `POP`, `DAT`, `MAT`.
- `TDCore.newNetwork(opts)` creates a graph with shared frame context: `{ frame, dt, time, bpm, beat, beatFrac, bar, width (def 96), height (def 96), network }`.
- **Lazy Dependency Evaluation:** Calling `op:cook(ctx)` evaluates inputs on demand, caches output per `cookFrame`, supports `lock` (freeze output), `bypass` (pass input 1 through), and catches/rate-limits cook errors safely with `pcall` + `_warnedErr`.
- **CHOP Parameter Binding:** Any parameter on any node can be live-driven by any CHOP channel via `op:bindPar(key, chopOp, channelName, scale, offset)` or a live Luau expression via `op:bindExpr(key, fn)`.
- **Cycle Protection:** `TDRuntime.luau` runs `Cycle(fromId, toId)` before accepting links so circular feedback paths cannot stack-overflow or freeze Studio.

### 10.2 Built-in One-Click Node Presets (`TDPalettePresets.luau`)

| Preset ID | Display Name | What It Generates |
| :--- | :--- | :--- |
| `audioFeedbackTunnel` | `Feedback Tunnel` | 8-node audio-reactive tunnel loop |
| `liquidNeonKaleidoscope` | `Liquid Kaleidoscope` | 6-node mirrored neon kaleidoscope |
| `rgbDelayPlasma` | `RGB Delay Plasma` | 5-node RGB-shifted plasma visual |
| `audioSpectrumWall` | `FFT Spectrum Wall` | 5-node live audio FFT spectrum wall |
| `superFormula3D` | `3D Holo Torus` | 6-node animated 3D superformula mesh rendered onto LED walls |
| `pointCloudVortex` | `PointCloud Vortex` | 6-node spinning 3D POP point cloud vortex |

### 10.3 Frame Baking & Caching (`TDRuntime.luau`)

- Renders frames into Roblox `EditableImage` buffers (`96x96` default, configurable).
- Can bake **60 frames** (**36** on low-spec touch devices) using `EncodingService` Zstd compression + Base64 encoding and cache them in:
  1. Optional static place folder: `kitFolder.TDBakedCache` / `ReplicatedStorage.BlurTDBakedCache`.
  2. Server DataStore: `blur_v1_tdcache` via `saveTDCache` / `loadTDCache`.

### 10.4 Display Projection Mapping (`TDCOMP.luau:projectionmapper`)

Projects a single `EditableImage` cleanly across flat, split, angled, overhead, or curved LED walls using surface axes detected from each panel's `SurfaceGui.Face` (`Front`, `Back`, `Left`, `Right`, `Top`, `Bottom`). Panels whose normals align within `Dot > 0.88` are clustered into walls automatically.

| Mode | Behavior |
| :--- | :--- |
| `stageUnfold` | Default. Unfolds angled/side walls into one continuous horizontal canvas across the whole stage |
| `spatialSlice` | Slices UVs directly by physical 3D world position across panels |
| `cylindrical` | Wraps UVs smoothly around curved/arc LED walls |
| `perWall` | Maps the full visual independently onto each detected wall cluster |
| `fitEach` | Maps full `0..1` UVs onto every individual LED panel |

### 10.5 The 7 Operator Families (513 Total Registered Operators)

| Family | Registered | Registry Achievable | Total Spec | Purpose |
| :--- | :---: | :---: | :---: | :--- |
| `COMP` | 35 | 28 native60 | 43 | Sub-networks, 3D cameras, lights, time, and `projectionmapper` |
| `TOP` | 114 | 79 bufferShader | 148 | 2D image/texture generators, color grading, blurs, composites, transforms, and 3D renderers |
| `CHOP` | 105 | 99 native60 | 171 | Audio DSP, LFOs, math, envelopes, triggers, beat clocks, sequencing, and parameter routing |
| `SOP` | 107 | 97 bufferShader | 112 | 3D procedural meshes, primitives, superformulas, L-systems, deformers, and topology |
| `POP` | 96 | 91 native60 | 104 | 3D point clouds, particle grids/spheres/tori, forces, math, and conversions |
| `DAT` | 43 | 40 native60 | 74 | Tables, text, scripts, data routing, and structured metadata |
| `MAT` | 13 | 11 native60 | 13 | Materials, shading properties, and surface styling |
| **Total** | **513** | **486** | **665** | **All 513 registered operators are listed in Appendix A** |

---

## 11. Audio Engine, Speakers & Audio-Reactive Lighting

`Modules/AudioEngine.luau` (826 lines) manages playback, mixing, spatial speakers, and live meter extraction:

- **Base volume:** `PLAYER_BASE_VOL = 0.25`.
- **Spatial Speaker Roles (`ROLE_EQ`):**

| Role | Low (dB) | Mid (dB) | High (dB) | Use Case |
| :--- | :---: | :---: | :---: | :--- |
| `full` | `0` | `0` | `0` | Full-range line arrays / mains |
| `sub` | `+2` | `-80` | `-80` | Subwoofers (isolates low end cleanly) |
| `top` | `-6` | `0` | `0` | Mid/high tops & fills |

- **Public API:** `playSong`, `stopSong`, `togglePause`, `seekTo`, `stepSong`, `setSpeedPitch`, `applyFilterGraph`, `setBand`, `setAllBands`, `setEq`, `setZoneGain`, `applyGroupSpeakerRole`, `getSelectedSpeakerNames`, `getTargetSummary`, `getMeters`, `getState`, `applyRemote`, `init`.
- **Audio-Reactive Link:** Live loudness/FFT meters feed directly into:
  - Effects engine (`audio/sub`, `mid`, `peak`, `master` bindings).
  - Visual node engine (`CHOPAudioDSP` operators driving `TOP` colors, pulses, zooms, or `POP` forces).
  - Cue Stack `Sound` triggers (rate-limited via `shared.cueSoundLastAt`).

> **Note on Roblox Audio Permissions:** Owned or public audio IDs are required for playback. Unowned/private audio IDs fail with `Requester does not have permission for Asset` in Studio Output.

---

## 12. Stage Hardware: Hoists, Pyro, Fireworks, OmegaFX, Drones, Cams & Crowd

### 12.1 Chain Hoists (`ServerHost.luau`, `Fixtures.luau`)

- Controlled server-side on `Heartbeat` (`raise`, `lower`, `stop`, homing via `state.hoistHoming`).
- Adjusts `RopeConstraint.Length` smoothly using `dir * speed * dt * 0.1`.
- Syncs offsets back to clients via `syncHoistOffsetFromServer` / `flushHoistOffsets` so attached fixtures stay aligned.

### 12.2 Pyro (`Core/PyroCatalog.luau`, `Modules/PyroEngine.luau`)

**21 built-in pyro presets** across 4 categories (all tintable via color controls):

- **Flames (4):** `wavo_fire` (Stage Fire Jet), `wavo_tall_flame` (Tall Flame Jet), `wavo_flame_bar` (Flame Bar), `bulb_fire` (Fireball Burst, one-shot).
- **Cryo & Atmosphere (6):** `wavo_co2` (CO2 Stage Jet), `wavo_eco2_jet` (Eco2 Blast), `wavo_geyser` (Cryo Geyser), `wavo_haze` (Stage Haze Machine), `wavo_fog` (Low Stage Fog), `bubbles` (Smoke Bubbles).
- **Sparks & Confetti (5):** `cold_spark` (Cold Sparkular), `stage_sparks` (Spark Fountain), `confetti` (Confetti Cannon, one-shot), `streamers` (Stadium Streamers, one-shot), `powder` (Powder Blaster, one-shot).
- **Mines & Comets (6):** `cone_mine`, `crackle_mine`, `spark_comet`, `big_boy_mine`, `spark_lines`, `fw_line`.

Each unit under `Rig.pyro/<Category>/<Unit>` needs only **1 anchored `use/emitter` Part** holding `ParticleEmitter`s and optional `Sound`s; decorative casing meshes live cleanly inside `model/` (optional, safe to swap anytime).

### 12.3 Fireworks & OmegaFX (`Core/PyroCatalog.luau`, `Core/OmegaFX/`)

- **14 built-in custom firework presets:** `big_shell`, `small_shell`, `drop_shell`, `dot_shell`, `bomb_shell`, `gold_willow`, `blue_peony`, `crimson_chry`, `saturn_ring` (`double_ring`), `heart_burst` (`heart`), `star_burst` (`star`), `spiral_gal` (`spiral`), `palm_tree` (`palm`), `rainbow_fin` (`rainbow` + `crackle`).
- **9 OmegaFX sequences:** `0 Left to Right`, `1 Right to Left`, `2 Outwards In`, `3 Shifted Out-In`, `4 Center Out`, `5 Shifted Center-Out`, `6 Odd First`, `7 Even First`, `8 Random`.
- Omega effect modules are dynamically scanned from `Core/OmegaFX/Effects/{Aerial,Comet,Mine}/Omega` (136 preset modules shipped in the distributed Roblox model).

### 12.4 Festival Drones (`Modules/DroneEngine.luau`, `Rig/drones/Positions.luau`)

- Public API: `getFormationNames`, `launchGrid`, `morphTo`, `returnHome`, `emergencyCut`, `setPyro`, `applyRemote`, `getState`, `init`.
- Moves swarms smoothly on the client using formation coordinate tables in `Positions.luau` (3,866 lines) with optional pyro payload toggles and emergency disarm/cut.

### 12.5 Broadcast Cams (`Modules/CamsEngine.luau`)

- Public API: `getCameraList`, `getFocusPoints`, `findCamByName`, `getState`, `getCurrentCFrame`, `setWatching`, `triggerCue`, `applyPatch`, `init`.
- Smoothly interpolates `CurrentCamera` between cues with FOV control and target tracking.
- Hooks `CharacterAdded` to guarantee the player's normal camera restores cleanly on respawn/reset, `Esc`, or exiting Watch mode.
- Physical camera parts in `Rig.cams` are auto-hidden at boot by `Bootstrap.server.luau`.

### 12.6 Crowd Glowsticks (`Modules/CrowdEngine.luau`)

- Distributes a `Tool` (`CanBeDropped = false`) into player `Backpack` synced across the server.
- Public API: `getState`, `applyState`, `init`.
- **11 built-in effects & directional spatial sweeps:**
  - `solid`, `sine`, `hold`
  - `sweep_td` (top-to-down), `sweep_dt` (down-to-top)
  - `sweep_rl` (right-to-left), `sweep_lr` (left-to-right)
  - `sweep_bl_tr`, `sweep_tr_bl`, `sweep_tl_br`, `sweep_br_tl`.

---

## 13. Macros, Show Commands (`;`), Roles & `Rig.security`

### 13.1 Macros (`Modules/MacrosEngine.luau`)

Vertical sequential action lists runnable from a pool tile, keybind, `;macro <name>`, or Timecode cue.

**All 12 Supported Macro Action Kinds (`macros.ACTION_KINDS`):**

| Kind | Example Arg | Behavior |
| :--- | :--- | :--- |
| `wait` | `1.0s` or `2b` | Pauses in seconds (`s`) or live BPM beats (`b`), clamped `0.02..60s` |
| `blackout` | `on` / `off` / `toggle` | Sets/toggles Blackout and syncs across server |
| `attr` | `dim=100` | Sets attribute on current `shared.selections` |
| `color` | `255,255,255` | Applies RGB color to current selections |
| `sweep` | `L:255,60,120` | Sets `Sweep L` or `Sweep H` color |
| `slot` | `Effects/Wave 1` | Resolves and triggers a pool slot by `Window/Slot` or slot name |
| `pyro` | `co2_jet` | Fires a pyro pulse by preset ID |
| `firework` | `star` | Launches a firework shape or Omega shell |
| `song` | `110636313131368` | Starts playback of an audio Asset ID |
| `cam` | `Cam_1_Front` | Cuts broadcast camera to named cam |
| `drone` | `morph:sphere` | Dispatches `launch`, `rth`, or `morph:<formation>` |
| `command` | `;announce SHOWTIME` | Executes any Blur show command |

### 13.2 Show Commands (`Modules/SecurityAndCommands.luau`, `ServerHost.luau`)

Primary prefix is **`;`** (also hooked into `TextChatService.SendingMessage`). The legacy `:` prefix is still accepted for compatibility. Commands can also be run from the Command Palette (`F2` / `~`).

| Command | Runs On | Behavior |
| :--- | :--- | :--- |
| `;fly` / `;unfly` | Client | Toggle/disable flight (`WASD`, `E`/`Space` up, `Q` down, speed `55`) |
| `;noclip` / `;clip` | Client | Toggle/disable character collision |
| `;blackout` | Client -> Server | Toggle blackout and broadcast |
| `;bpm <20..300>` | Client -> Server | Set master BPM (clamped `20..300`) |
| `;cam <name>` | Client | Cut Broadcast Cam to `<name>` (FOV `70`) |
| `;macro <name>` | Client | Run macro matching `<name>` |
| `;announce <text>` / `;h <text>` | Server | Display top banner on all players' screens for `4.5s` |
| `;kick <player>` | Server | Kick target player (cannot kick self) |
| `;bring <player>` | Server | Teleport target in front of operator |
| `;tp <player>` / `;to <player>` | Server | Teleport operator in front of target |
| `;respawn [player]` / `;re [player]` | Server | Reload character (defaults to self) |
| `;god [player]` | Server | Set `MaxHealth` and `Health` to `math.huge` |
| `;speed <4..120>` | Server | Set operator `WalkSpeed` (clamped `4..120`) |
| `;lockserver` / `;unlockserver` | Forwarded only | Sent by client to server; no handler exists in `ServerHost.luau` yet |

### 13.3 Role Hierarchy & `Rig.security` Barriers

**Default Roles (`sec.DEFAULT_ROLES`):**

| ID | Name | Rank | Chat Tag | Color |
| :--- | :--- | :---: | :---: | :--- |
| `owner` | Owner | `100` | `[OWNER]` | `255, 210, 80` |
| `admin` | Admin | `80` | `[ADMIN]` | `255, 95, 95` |
| `operator` | Lighting Op | `60` | `[OP]` | `95, 185, 255` |
| `vip` | VIP | `30` | `[VIP]` | `215, 130, 255` |
| `guest` | Guest | `0` | (none) | `180, 185, 195` |

Each role supports manual assignment (`userRoles[UserId]`), `gamepassId`, and `groupId` + `minGroupRank` auto-assignment.

**`Rig.security` Invisible Barriers:** Place any `BasePart` inside `Rig.security` (or `Workspace.Security`). For players below the wall's `minRank` (default `30`), `CanCollide = true` (and `LocalTransparencyModifier = 0` when `opaque = true`). Players at or above `minRank` walk straight through with `CanCollide = false` and `LocalTransparencyModifier = 1`.

---

## 14. Persistence, DataStore Limits, Flux Importer & Diagnostics

### 14.1 DataStore Architecture & 4 MB / 50-Char Guards (`ServerHost.luau`)

- **Primary Store:** `blur_v1_showfiles` (scope `'showfiles'`).
- **Additional Stores:** `blur_v1_showfiles_legacy` (scope `'showfiles'`), `blur_v1_tdcache`, and `flux kit` (for legacy Flux import).
- **50-Character Key Guard:** `local safeKey = tostring(state.showfileName or 'show'):sub(1, 50)`.
- **4 MB Payload Guard:** Before `store:SetAsync(safeKey, payload)`:
  1. Iteratively removes oldest `payload.history` entries until encoded JSON is `< 3,200,000` bytes.
  2. If still `> 4,194,304` bytes, clears `payload.history = {}` and re-encodes.
  3. If still `> 4,194,304` bytes, emits a clear warning and returns `false` instead of silently failing.
- All DataStore calls run inside `pcall()`.

### 14.2 Flux-to-Blur Importer (`Modules/FluxImporter.luau`)

- API: `init`, `findFluxRoot`, `scan`, `runImport`, `openImportModal`.
- Scans existing Flux rigs/show data in the place (and optionally `flux kit` DataStore) and converts compatible groups, presets, and rig structures directly into Blur v1.

### 14.3 ProTools, Atmosphere Baseline & Diagnostics (`Modules/ProTools.luau`)

- **`openAtmosphereModal`:** Captures original Roblox `Lighting` properties on startup and exposes **Restore Original Lighting** so mood presets (`Dark Warehouse`, `Golden Sunset`, `Daylight Festival`) never permanently overwrite your place's lighting.
- **`openPatchSheet`:** Quick overview of patched rig fixtures.
- **`openAimModal` / `aimSelectionsAtPoint`:** Aim all selected moving heads at a single 3D stage target point.
- **`autoBuildStarterShow`:** Generates a starter layout quickly on a fresh rig.
- **`openScreenLockModal`:** Locks the console screen against accidental clicks.
- **`openCommandPalette`:** Keyboard command palette (`F2` / `~`).
- **`mountPerfHud`:** Live FPS / performance HUD toggle.
- **`openStudioAiBuilder`:** Studio-only pre-show builder tool.

---

## 15. Worked End-to-End Live Show Examples

### Example 1: Building a Complete Song Drop from Scratch

**Goal:** Profiles sweep into an overhead fan during the buildup, snap white with a strobe blinder hit + CO2 blast on the drop, then shift into a blue/magenta audio-reactive visual wall.

1. **Patch & Group:**
   - Open **Select Fixtures**, select all `profile` fixtures, and save them as Group **`All Profiles`**.
   - Select all `par` fixtures, save as Group **`All PARs`**.
   - Select `Co2/1` under `pyro` (or verify it appears in the Pyro window).
2. **Create Buildup Look (Playback 1):**
   - Select **`All Profiles`**, click **`Locate`** (Dim `100`, Shutter `100`, upright white).
   - Set **Color** to deep cyan (`0, 200, 255`), adjust **Pan/Tilt** into an inward fan, lower **Zoom** to `15`, and store as **Position Preset `Fan In`**.
   - Record into **Playback 1** (`Buildup Fan`, fade `2.0s`).
3. **Create Drop Hit (Step + Pyro):**
   - Create a **Step** (`Drop Blinder`) on **`All PARs`**: `dim = 100`, `color = white`, `wait = 0`, `attack = 0.05`, `dwell = 0.25`, `decay = 0.8`, `revert = yes`.
   - Confirm `wavo_co2` pad works in the **Pyro** window.
4. **Create Visual Wall (Node Graph):**
   - Open the **Node Graph** editor, load preset **`FFT Spectrum Wall`** (`audioSpectrumWall`) or **`Feedback Tunnel`** (`audioFeedbackTunnel`).
   - Connect output to **`COMP:projectionmapper`** set to `mode = 'stageUnfold'` targeting your `Rig.main.display` panels.
   - Start your song in **Songs / Song Player** (using an owned/public Audio ID).
5. **Create One-Click Drop Macro (`Drop 1`):**
   - Add Macro actions in order:
     1. `cam` -> `Cam_1_Front`
     2. `slot` -> `Steps/Drop Blinder`
     3. `pyro` -> `wavo_co2`
     4. `color` -> `255,40,180`
     5. `command` -> `;announce DROP!`
   - Trigger the macro live on the beat (or bind it to a keyboard key via **Keybinds**, or drop it onto a **Timecode** lane at the exact drop timestamp!).
6. **Save Safely:**
   - Run **Save** (check key <= 50 chars and size < 4 MB). Enable Studio API Services when testing persistence across Play sessions.

### Example 2: Festival Opener with Drones, Hoists & OmegaFX

1. Open **Hoist**, lower truss group slightly (`Lower`), then verify `Home` returns cleanly.
2. Open **Drones**, click **`Launch Grid`**, morph into your opening shape (`morphTo`), and arm **`Return Home`** (keep **`Emergency Cut`** accessible!).
3. Open **Fireworks**, pick Omega sequence **`4 Center Out`**, select an Aerial/Comet shell, and fire on the chorus.
4. Bind **Crowd** glowsticks to `sweep_lr` (Left-to-Right cyan/white) so the audience visually matches the stage sweep.
5. Run `;blackout` after the encore, then click **Restore Original Lighting** if you changed Atmosphere mood presets.

### Example 3: Custom Audio-Reactive Node Patch (Step-by-Step)

1. Spawn **`CHOP:audio`** (or **`CHOP:audiospectrum`**) -> reads live playback audio levels.
2. Wire to **`CHOP:math`** (scale `0..1` -> `0.5..2.0`) and **`CHOP:lag`** (smooth release so visuals do not jitter).
3. Spawn **`TOP:circle`** (or **`TOP:noise`** / **`TOP:superformula`** via `SOP` + `TOP:render`).
4. Bind **`radius`** (or `scale`) of the generator to the smoothed `CHOP:lag` channel using **`bindPar`**.
5. Pipe through **`TOP:hsvadjust`** -> **`TOP:glow`** / **`TOP:bloom`** -> **`COMP:projectionmapper`** (`cylindrical` for curved walls, `stageUnfold` for flat + side wings).
6. Optionally click **Bake Cache** in `TDRuntime` to compress 60 smooth frames into Zstd+Base64 for zero-lag mobile/low-spec playback.

### Example 4: Troubleshooting "Why No Output?" in 30 Seconds

1. **Check the Live Fixture Sheet badge:**
   - `PK` = Parked (Unpark it).
   - `BLK` = Blackout active (run `;blackout` or click Blackout button).
   - `STM` = Stomped (Clear Stomp to let Effects run again).
   - `SUP` = Super Playback overriding programmer/effects.
2. **Check Shutter:** Confirm `shutter = 100` (open).
3. **Check `use/` Path:** Confirm the model has `use/lamp/light` (or `use/pixels/1/*`) matching `FixtureSpecs.luau`.
4. **Check Output Window:** Look for `Requester does not have permission for Asset` (private Audio ID or Restricted third-party Mesh/Texture).
5. **Check Reducer:** Toggle Reducer off temporarily in **About** if a dense pixel bar looks unlit.

---

## 16. Known Code Gaps & Release Notes (v1.0.0)

Honest list of minor gaps identified directly from the v1.0.0 source:

1. **`;lockserver` / `;unlockserver`:** Forwarded by `SecurityAndCommands.luau` line 203, but `ServerHost.luau` does not currently implement handlers for those two commands.
2. **`Rig.security` Laser Raycast Exclusion:** `Fixtures.luau` does not yet explicitly add `Rig.security` invisible walls to laser `RaycastParams` exclusions.
3. **`Settings.luau` `LocaleCode` Type Alias:** Line 37 lists 5 codes (`en`, `es`, `fr`, `de`, `pt`), while `Locale.luau` supports 11 (`en`, `es`, `ru`, `hi`, `ro`, `zh`, `pt`, `de`, `tr`, `id`, `nl`).
4. **Display Projection Mapper Modes:** Ships with 5 modes (`stageUnfold`, `spatialSlice`, `cylindrical`, `perWall`, `fitEach`).
5. **Bundled Binary Assets:** Binary Roblox instances (3D models, textures, and the 136 tiny `Core/OmegaFX/Effects` preset modules) live inside the distributed Roblox model rather than this git repo.
6. **External Asset Privacy:** In Roblox Studio, third-party meshes/audio uploaded under accounts with Asset Privacy set to Restricted cannot load for other creators unless their owners set them to **Open Use**.

---

## 17. Appendix A: Complete 513-Operator Node Reference (`TDEngine`)

Every registered operator across all 7 families extracted directly from `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/`. Note: `TDOperatorRegistry.luau` registers **513** total operators (`COMP` 35, `TOP` 114, `CHOP` 105, `SOP` 107, `POP` 96, `DAT` 43, `MAT` 13).

#### COMP (35 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `actor` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `ambientlight` | `color = {0.2, 0.2, 0.25}, brightness = 1` | `TDEngine/TDCOMP.luau` |
| `animation` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `annotate` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `base` | `subNetwork = nil, outputSlot = 'out1'` | `TDEngine/TDCOMP.luau` |
| `blend` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `bone` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `bulletsolver` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `button` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `camera` | `tx = 0, ty = 10, tz = 30, lookX = 0, lookY = 8, lookZ = 0, fov = 55` | `TDEngine/TDCOMP.luau` |
| `camerablend` | `blend = 0.5` | `TDEngine/TDCOMP.luau` |
| `constraint` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `container` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `environmentlight` | `color = {1, 1, 1}, brightness = 1` | `TDEngine/TDCOMP.luau` |
| `field` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `flowEmitter` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `force` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `geometry` | `tx = 0, ty = 8, tz = 0, rx = 0, ry = 0, rz = 0, sx = 1, sy = 1, sz = 1` | `TDEngine/TDCOMP.luau` |
| `geotext` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `glsl` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `handle` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `impulseforce` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `light` | `type = 'spot', color = {1, 1, 1}, brightness = 4, range = 60, angle = 45` | `TDEngine/TDCOMP.luau` |
| `list` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `null` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `opviewer` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `parameter` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `projectionmapper` | `displays = {}, mode = 'stageUnfold'` | `TDEngine/TDCOMP.luau` |
| `replicator` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `select` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `slider` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `table` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `text` | `value = 0` | `TDEngine/TDCOMP.luau` |
| `time` | `bpm = 120, play = true, reset = false` | `TDEngine/TDCOMP.luau` |
| `widget` | `value = 0` | `TDEngine/TDCOMP.luau` |

#### TOP (114 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `add` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `analyze` | `operation = 'average'` | `TDEngine/top/TOPColor.luau` |
| `antialias` | (passthrough / no params) | `TDEngine/top/TOPFilters.luau` |
| `bloom` | `threshold = 0.45, radius = 3, inputLevel = 1.0, bloomIntensity = 0.85, glowIntensity = 0.25, glowColor = {1, 0.85, 1}` | `TDEngine/top/TOPFilters.luau` |
| `blur` | `size = 3` | `TDEngine/top/TOPFilters.luau` |
| `cache` | `cacheSize = 16, outputIndex = 0` | `TDEngine/top/TOPFilters.luau` |
| `cacheselect` | `cacheOp = nil, index = 4` | `TDEngine/top/TOPFilters.luau` |
| `cartesiantopolar` | `mode = 'cartesianToPolar'` | `TDEngine/top/TOPPaletteFilters.luau` |
| `changecolor` | `fromColor={1,0,0}, toColor={0,1,1}, tolerance=0.25` | `TDEngine/top/TOPPaletteFilters.luau` |
| `changetocolor` | `fromColor={1,0,0},toColor={0,1,1},tolerance=0.25` | `TDEngine/top/TOPPaletteFilters.luau` |
| `channelmix` | `rr=1,rg=0,rb=0,gr=0,gg=1,gb=0,br=0,bg=0,bb=1` | `TDEngine/top/TOPColor.luau` |
| `checker` | `cols = 8, rows = 8, colorA = {1, 1, 1, 1}, colorB = {0, 0, 0, 1}` | `TDEngine/top/TOPGenerators.luau` |
| `chopto` | `gain = 1.0` | `TDEngine/top/TOPGenerators.luau` |
| `chromakey` | `keyHue = 0.33, hueRange = 0.12, minSat = 0.25, minVal = 0.2, softness = 0.08` | `TDEngine/top/TOPColor.luau` |
| `circle` | `cx = 0.5, cy = 0.5, rx = 0.3, ry = 0.3, softness = 0.03, borderWidth = 0, fillColor = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}` | `TDEngine/top/TOPGenerators.luau` |
| `colorthreshold` | `threshold=0.5,softness=0.05` | `TDEngine/top/TOPPaletteFilters.luau` |
| `composite` | `operand = 'over', opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `constant` | `r = 0, g = 0, b = 0, a = 1` | `TDEngine/top/TOPGenerators.luau` |
| `convolve` | `kernel={0,-1,0,-1,5,-1,0,-1,0},divisor=1,bias=0` | `TDEngine/top/TOPFilters.luau` |
| `cornerpin` | `tl={0,0}, tr={1,0}, bl={0,1}, br={1,1}, extend='zero'` | `TDEngine/top/TOPTransform.luau` |
| `crop` | `left=0, right=1, bottom=0, top=1` | `TDEngine/top/TOPTransform.luau` |
| `cross` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `cubemap` | (passthrough / no params) | `TDEngine/top/TOPGenerators.luau` |
| `dent` | `widthMin=0, widthMax=0.7, cx=0, cy=0` | `TDEngine/top/TOPPaletteFilters.luau` |
| `depth` | (passthrough / no params) | `TDEngine/top/TOPFilters.luau` |
| `difference` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `dilate` | `radius = 1, erode = false` | `TDEngine/top/TOPPaletteFilters.luau` |
| `displace` | `weightX = 0.15, weightY = 0.15, extend = 'repeat'` | `TDEngine/top/TOPTransform.luau` |
| `edge` | `strength = 2.0` | `TDEngine/top/TOPFilters.luau` |
| `emboss` | `strength = 1.5` | `TDEngine/top/TOPFilters.luau` |
| `feedback` | `targetOp = nil, pulseReset = false` | `TDEngine/top/TOPFilters.luau` |
| `feedbackedge` | `strength=2` | `TDEngine/top/TOPPaletteFilters.luau` |
| `fit` | (passthrough / no params) | `TDEngine/top/TOPTransform.luau` |
| `flip` | `flipX = true, flipY = false` | `TDEngine/top/TOPTransform.luau` |
| `flow` | `viscosity = 0.025, scale = 3.5, speed = 0.6` | `TDEngine/top/TOPFilters.luau` |
| `function` | `func = 'sin', exponent = 2.0` | `TDEngine/top/TOPColor.luau` |
| `glsl` | `shader = nil` | `TDEngine/top/TOPFilters.luau` |
| `glslmulti` | `shader = nil` | `TDEngine/top/TOPFilters.luau` |
| `hsvadjust` | `hueoffset = 0, satmult = 1, valmult = 1` | `TDEngine/top/TOPColor.luau` |
| `hsvblur` | `size=3` | `TDEngine/top/TOPPaletteFilters.luau` |
| `hsvtorgb` | (passthrough / no params) | `TDEngine/top/TOPColor.luau` |
| `importselect` | (passthrough / no params) | `TDEngine/top/TOPComposite.luau` |
| `in` | (passthrough / no params) | `TDEngine/top/TOPComposite.luau` |
| `inside` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `julia` | `cx = 0, cy = 0, scale = 1.0, iter = 18, cr = -0.72, ci = 0.27015` | `TDEngine/top/TOPGenerators.luau` |
| `layer` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `layermix` | `opacity = 0.5` | `TDEngine/top/TOPComposite.luau` |
| `layout` | `align = 'grid'` | `TDEngine/top/TOPComposite.luau` |
| `lensdistort` | `k1 = 0.35, k2 = 0, extend = 'zero'` | `TDEngine/top/TOPTransform.luau` |
| `level` | `blacklevel = 0, brightness = 1, gamma = 1, contrast = 1, invert = 0, opacity = 1` | `TDEngine/top/TOPColor.luau` |
| `lighttunnel` | `radius = 0.45, cx = 0, cy = 0` | `TDEngine/top/TOPPaletteFilters.luau` |
| `limit` | `type = 'clamp', min = 0, max = 1, quantize = 0` | `TDEngine/top/TOPColor.luau` |
| `lookup` | `useLuma = true` | `TDEngine/top/TOPColor.luau` |
| `lumablur` | `maxSize = 5` | `TDEngine/top/TOPFilters.luau` |
| `lumalevel` | `brightness = 1, contrast = 1, gamma = 1` | `TDEngine/top/TOPColor.luau` |
| `mandelbrot` | `cx = 0.5, cy = 0, scale = 0.35, iter = 20` | `TDEngine/top/TOPGenerators.luau` |
| `math` | `preAdd = 0, mult = 1, postAdd = 0` | `TDEngine/top/TOPColor.luau` |
| `matte` | `channel = 'luma'` | `TDEngine/top/TOPComposite.luau` |
| `mirror` | `axis = 'both'` | `TDEngine/top/TOPTransform.luau` |
| `monochrome` | `rWeight = 0.2989, gWeight = 0.5870, bWeight = 0.1140` | `TDEngine/top/TOPColor.luau` |
| `moviefilein` | `frames = nil, fps = 24, loop = true, speed = 1.0` | `TDEngine/top/TOPGenerators.luau` |
| `multiply` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `noise` | `type = 'simplex', period = 4.0, harmonics = 3, harmonicSpread = 2.0, harmonicGain = 0.5, exponent = 1.0, amp = 0.5, offset = 0....` | `TDEngine/top/TOPGenerators.luau` |
| `normalmap` | `strength = 3` | `TDEngine/top/TOPFilters.luau` |
| `null` | (passthrough / no params) | `TDEngine/top/TOPComposite.luau` |
| `opencolorio` | `mode = 'aces'` | `TDEngine/top/TOPColor.luau` |
| `opviewer` | (passthrough / no params) | `TDEngine/top/TOPComposite.luau` |
| `out` | (passthrough / no params) | `TDEngine/top/TOPComposite.luau` |
| `outside` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `over` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `pack` | (passthrough / no params) | `TDEngine/top/TOPComposite.luau` |
| `pixelate` | `pixelSize = 6` | `TDEngine/top/TOPPaletteFilters.luau` |
| `pixelrelocator` | `weightX=0.2,weightY=0.2` | `TDEngine/top/TOPPaletteFilters.luau` |
| `pointfilein` | (passthrough / no params) | `TDEngine/top/TOPGenerators.luau` |
| `pointfileselect` | (passthrough / no params) | `TDEngine/top/TOPGenerators.luau` |
| `pointillize` | `cellSize = 8, dotScale = 0.85` | `TDEngine/top/TOPPaletteFilters.luau` |
| `pointtransform` | `tx=0,ty=0,tz=0,scale=1` | `TDEngine/top/TOPTransform.luau` |
| `popto` | `mode = 'color', range = 20` | `TDEngine/top/TOPGenerators.luau` |
| `prefiltermap` | `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWi...` | `TDEngine/top/TOPTransform.luau` |
| `projection` | `mode = 'cartesianToPolar'` | `TDEngine/top/TOPTransform.luau` |
| `projectorblend` | `leftSoft=0.12, rightSoft=0.12, topSoft=0, bottomSoft=0, gamma=1.8` | `TDEngine/top/TOPPaletteFilters.luau` |
| `radialblur` | `cx = 0.5, cy = 0.5, samples = 8, strength = 0.25` | `TDEngine/top/TOPFilters.luau` |
| `ramp` | `type = 'horizontal', phase = 0, period = 1, colorA = {0, 0, 0}, colorB = {1, 1, 1}, stops = nil` | `TDEngine/top/TOPGenerators.luau` |
| `rectangle` | `cx = 0.5, cy = 0.5, sx = 0.5, sy = 0.5, rotate = 0, borderWidth = 0, softness = 0.02, fillColor = {1, 1, 1, 1}, bgColor = {0, 0...` | `TDEngine/top/TOPGenerators.luau` |
| `remap` | `extend = 'repeat'` | `TDEngine/top/TOPTransform.luau` |
| `render` | `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWi...` | `TDEngine/top/TOPTransform.luau` |
| `renderpass` | `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWi...` | `TDEngine/top/TOPTransform.luau` |
| `renderselect` | `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWi...` | `TDEngine/top/TOPTransform.luau` |
| `rendersimple` | `camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWi...` | `TDEngine/top/TOPTransform.luau` |
| `reorder` | `r='r',g='g',b='b',a='a'` | `TDEngine/top/TOPColor.luau` |
| `resolution` | (passthrough / no params) | `TDEngine/top/TOPTransform.luau` |
| `rgbablur` | `size=3` | `TDEngine/top/TOPPaletteFilters.luau` |
| `rgbadelay` | `rDelay=0, gDelay=4, bDelay=8, maxFrames=16` | `TDEngine/top/TOPPaletteFilters.luau` |
| `rgbcontrast` | `rContrast=1.2, gContrast=1.0, bContrast=1.2` | `TDEngine/top/TOPPaletteFilters.luau` |
| `rgbkey` | `r=0,g=0,b=0,tolerance=0.15,softness=0.05` | `TDEngine/top/TOPColor.luau` |
| `rgbtohsv` | (passthrough / no params) | `TDEngine/top/TOPColor.luau` |
| `screen` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `script` | `shader = nil` | `TDEngine/top/TOPFilters.luau` |
| `select` | `targetOp = nil` | `TDEngine/top/TOPComposite.luau` |
| `slope` | `strength = 3` | `TDEngine/top/TOPFilters.luau` |
| `spectrum` | `gain = 2.0` | `TDEngine/top/TOPGenerators.luau` |
| `ssao` | `strength = 1.5` | `TDEngine/top/TOPFilters.luau` |
| `stoner` | `tl={0,0},tr={1,0},bl={0,1},br={1,1}` | `TDEngine/top/TOPPaletteFilters.luau` |
| `subtract` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |
| `svg` | `points = {{0.5, 0.15}, {0.85, 0.85}, {0.15, 0.85}}, fillColor = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}` | `TDEngine/top/TOPGenerators.luau` |
| `switch` | `index = 1` | `TDEngine/top/TOPComposite.luau` |
| `text` | `text = 'BLUR', scale = 3, color = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}` | `TDEngine/top/TOPGenerators.luau` |
| `texture3d` | (passthrough / no params) | `TDEngine/top/TOPGenerators.luau` |
| `threshold` | `threshold = 0.5, softness = 0.05` | `TDEngine/top/TOPColor.luau` |
| `tile` | `repeatX = 2, repeatY = 2, reflectX = false, reflectY = false` | `TDEngine/top/TOPTransform.luau` |
| `timemachine` | `cacheSize = 12` | `TDEngine/top/TOPFilters.luau` |
| `tonemap` | `exposure = 1.0` | `TDEngine/top/TOPColor.luau` |
| `transform` | `tx = 0, ty = 0, rotate = 0, sx = 1, sy = 1, extend = 'zero'` | `TDEngine/top/TOPTransform.luau` |
| `under` | `opacity = 1.0` | `TDEngine/top/TOPComposite.luau` |

#### CHOP (105 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `analyze` | `functionType='average'` | `TDEngine/chop/CHOPMathControl.luau` |
| `angle` | `mode='degToRad'` | `TDEngine/chop/CHOPMathControl.luau` |
| `attribute` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `audioanalysis` | `lowGain = 1.8, midGain = 2.2, highGain = 2.6, kickThreshold = 1.35, snareThreshold = 1.45, smooth = 0.18` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `audioanalyzer` | `analyzer = nil, gain = 1.0, bins = 48` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `audiobandeq` | `lowGain=1, midGain=1, highGain=1` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `audiodynamics` | `threshold=0.6, ratio=4, gate=0.02` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `audiofilein` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `audiofilter` | `type = 'lowpass', cutoff = 12, q = 0.707` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `audioparaeq` | `freq=10, q=1.4, gainDb=6` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `audioplay` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `audiorender` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `audiospectrum` | `analyzer = nil, gain = 1.0, bins = 48` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `beat` | `beatsPerBar = 4` | `TDEngine/chop/CHOPGenerators.luau` |
| `bind` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `blend` | `cross=0.5` | `TDEngine/chop/CHOPRouting.luau` |
| `bulletsolver` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `clip` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `clipblender` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `clock` | (passthrough / no params) | `TDEngine/chop/CHOPGenerators.luau` |
| `composite` | `combine='add'` | `TDEngine/chop/CHOPRouting.luau` |
| `constant` | `channels = {chan1 = 0}` | `TDEngine/chop/CHOPGenerators.luau` |
| `copy` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `count` | `threshold=0.5, min=0, max=7, loop=true, reset=false` | `TDEngine/chop/CHOPMathControl.luau` |
| `cross` | `cross=0.5` | `TDEngine/chop/CHOPRouting.luau` |
| `cycle` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `datto` | `col=1` | `TDEngine/chop/CHOPRouting.luau` |
| `delay` | `frames=10` | `TDEngine/chop/CHOPMathControl.luau` |
| `delete` | `channel=''` | `TDEngine/chop/CHOPRouting.luau` |
| `envelope` | `attack=0.02, release=0.15` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `event` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `expression` | `fn=nil` | `TDEngine/chop/CHOPMathControl.luau` |
| `extend` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `fan` | `channels=4` | `TDEngine/chop/CHOPMathControl.luau` |
| `feedback` | `targetOp=nil` | `TDEngine/chop/CHOPMathControl.luau` |
| `filein` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `filter` | `width=8` | `TDEngine/chop/CHOPMathControl.luau` |
| `function` | `func='sin', exponent=2` | `TDEngine/chop/CHOPMathControl.luau` |
| `gesture` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `handle` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `hold` | `threshold=0.5` | `TDEngine/chop/CHOPMathControl.luau` |
| `importselect` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `in` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `info` | `targetOp=nil` | `TDEngine/chop/CHOPGenerators.luau` |
| `interpolate` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `inversecurve` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `inversekin` | `l1=5,l2=5` | `TDEngine/chop/CHOPMathControl.luau` |
| `join` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `keyboardin` | `key='Space'` | `TDEngine/chop/CHOPGenerators.luau` |
| `keyframe` | `keys={{0,0},{0.5,1},{1,0}}, loop=true` | `TDEngine/chop/CHOPGenerators.luau` |
| `lag` | `lagUp=0.05, lagDown=0.25` | `TDEngine/chop/CHOPMathControl.luau` |
| `laser` | `scale=0.1, samples=12` | `TDEngine/chop/CHOPAudioDSP.luau` |
| `lfo` | `type = 'sin', frequency = 1, phase = 0, amplitude = 1, offset = 0, syncBpm = false, channelName = 'chan1'` | `TDEngine/chop/CHOPGenerators.luau` |
| `limit` | `type='clamp', min=0, max=1, quantizeStep=0` | `TDEngine/chop/CHOPMathControl.luau` |
| `logic` | `op='and', threshold=0.5, invert=false` | `TDEngine/chop/CHOPMathControl.luau` |
| `lookup` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `math` | `preAdd=0, mult=1, postAdd=0, fromMin=0, fromMax=1, toMin=0, toMax=1, useRange=false, combine='add'` | `TDEngine/chop/CHOPMathControl.luau` |
| `merge` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `mousein` | (passthrough / no params) | `TDEngine/chop/CHOPGenerators.luau` |
| `mouseout` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `noise` | `period=1, amp=1, offset=0, seed=1, length=1, channelName='chan1'` | `TDEngine/chop/CHOPGenerators.luau` |
| `null` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `object` | `part=nil` | `TDEngine/chop/CHOPGenerators.luau` |
| `out` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `override` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `panel` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `parameter` | `targetOp=nil, paramName=''` | `TDEngine/chop/CHOPGenerators.luau` |
| `pattern` | `type='ramp', length=64, cycles=1, amp=1, offset=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `perform` | (passthrough / no params) | `TDEngine/chop/CHOPGenerators.luau` |
| `phaser` | `count=16, edge=0.25` | `TDEngine/chop/CHOPGenerators.luau` |
| `popto` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `pulse` | `value=0, pulse=false` | `TDEngine/chop/CHOPGenerators.luau` |
| `record` | `active=true,maxFrames=300` | `TDEngine/chop/CHOPRouting.luau` |
| `rename` | `to='chan1'` | `TDEngine/chop/CHOPRouting.luau` |
| `renderpick` | `value=0` | `TDEngine/chop/CHOPGenerators.luau` |
| `reorder` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `replace` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `resample` | `length=32` | `TDEngine/chop/CHOPRouting.luau` |
| `scan` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `script` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `scurve` | `length=64, steepness=3` | `TDEngine/chop/CHOPGenerators.luau` |
| `select` | `channel='chan1'` | `TDEngine/chop/CHOPRouting.luau` |
| `sequencer` | `steps={1,0,0.5,0,1,0,0.8,0.2}, stepBeats=0.5` | `TDEngine/chop/CHOPGenerators.luau` |
| `shift` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `shuffle` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `slope` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `sopto` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `sort` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `speed` | `min=0, max=360, limitType='loop', reset=false` | `TDEngine/chop/CHOPMathControl.luau` |
| `splice` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `spring` | `springConst=40, damping=6, mass=1` | `TDEngine/chop/CHOPMathControl.luau` |
| `stretch` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `switch` | `index=1` | `TDEngine/chop/CHOPRouting.luau` |
| `timecode` | `fps=30` | `TDEngine/chop/CHOPGenerators.luau` |
| `timeline` | `start=1, endFrame=600` | `TDEngine/chop/CHOPGenerators.luau` |
| `timer` | `length=4, cycle=true, running=true, reset=false` | `TDEngine/chop/CHOPGenerators.luau` |
| `timeslice` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `topto` | `u=0.5,v=0.5,mode='average'` | `TDEngine/chop/CHOPRouting.luau` |
| `trail` | `length=64` | `TDEngine/chop/CHOPMathControl.luau` |
| `transform` | `tx=0,ty=0,tz=0,rx=0,ry=0,rz=0,sx=1,sy=1,sz=1` | `TDEngine/chop/CHOPMathControl.luau` |
| `transformxyz` | (passthrough / no params) | `TDEngine/chop/CHOPMathControl.luau` |
| `trigger` | `threshold=0.5, attack=0.04, decay=0.15, sustain=0.4, release=0.3, peak=1` | `TDEngine/chop/CHOPMathControl.luau` |
| `trim` | `start=1,endIdx=32` | `TDEngine/chop/CHOPRouting.luau` |
| `warp` | (passthrough / no params) | `TDEngine/chop/CHOPRouting.luau` |
| `wave` | `type = 'sin', length = 64, period = 1, phase = 0, amp = 1, offset = 0` | `TDEngine/chop/CHOPGenerators.luau` |

#### SOP (107 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `add` | `points={{0,0,0}}` | `TDEngine/sop/SOPPrimitives.luau` |
| `align` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `arm` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `attribute` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `attributecreate` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `basis` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `blend` | `weight=0.5` | `TDEngine/sop/SOPDeformers.luau` |
| `bonegroup` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `boolean` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `box` | `sx=4,sy=4,sz=4` | `TDEngine/sop/SOPPrimitives.luau` |
| `bridge` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `cache` | `active=true` | `TDEngine/sop/SOPTopology.luau` |
| `cap` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `capture` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `captureregion` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `carve` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `chopto` | (passthrough / no params) | `TDEngine/sop/SOPPrimitives.luau` |
| `circle` | `radius=4,divisions=20` | `TDEngine/sop/SOPPrimitives.luau` |
| `clay` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `clip` | `originY=0` | `TDEngine/sop/SOPTopology.luau` |
| `convert` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `copy` | `copies=4,tx=2,ty=0,tz=0,scaleStep=1` | `TDEngine/sop/SOPTopology.luau` |
| `creep` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `curveclay` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `curvesect` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `datto` | (passthrough / no params) | `TDEngine/sop/SOPPrimitives.luau` |
| `deform` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `delete` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `divide` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `extrude` | `depth=1` | `TDEngine/sop/SOPTopology.luau` |
| `facet` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `filein` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `fillet` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `fit` | `targetSize=8` | `TDEngine/sop/SOPTopology.luau` |
| `font` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `force` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `fractal` | `scale=1` | `TDEngine/sop/SOPDeformers.luau` |
| `grid` | `sizeX=10,sizeZ=10,rows=14,cols=14` | `TDEngine/sop/SOPPrimitives.luau` |
| `group` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `hole` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `importselect` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `in` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `inversecurve` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `isosurface` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `join` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `joint` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `lattice` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `limit` | `min=-10,max=10,quantize=0` | `TDEngine/sop/SOPDeformers.luau` |
| `line` | `p0={-5,0,0},p1={5,0,0},points=16` | `TDEngine/sop/SOPPrimitives.luau` |
| `linethick` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `lod` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `lsystem` | `generations=3,angle=25,stepLen=1.5,axiom='F',rule='F[+F]F[-F]F'` | `TDEngine/sop/SOPPrimitives.luau` |
| `magnet` | `cx=0,cy=0,cz=0,radius=6,strength=2` | `TDEngine/sop/SOPDeformers.luau` |
| `material` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `merge` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `metaball` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `model` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `noise` | `amp=1.2, period=3, tz=0, axis='all'` | `TDEngine/sop/SOPDeformers.luau` |
| `null` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `objectmerge` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `out` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `particle` | `count=64,gravity=-3,speed=5,life=2.5` | `TDEngine/sop/SOPPrimitives.luau` |
| `point` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `polyloft` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `polypatch` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `polyreduce` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `polyspline` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `polystitch` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `popto` | (passthrough / no params) | `TDEngine/sop/SOPPrimitives.luau` |
| `primitive` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `profile` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `project` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `rails` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `raster` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `ray` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `rectangle` | `sx=6,sy=4` | `TDEngine/sop/SOPPrimitives.luau` |
| `refine` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `resample` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `revolve` | `divisions=18` | `TDEngine/sop/SOPTopology.luau` |
| `script` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `select` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `sequenceblend` | `weight=0.5` | `TDEngine/sop/SOPDeformers.luau` |
| `skin` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `sort` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `sphere` | `radius=4,rows=12,cols=18` | `TDEngine/sop/SOPPrimitives.luau` |
| `spring` | `springConst=25,damping=4` | `TDEngine/sop/SOPDeformers.luau` |
| `sprinkle` | `count=100` | `TDEngine/sop/SOPTopology.luau` |
| `sprite` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `stitch` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `subdivide` | `depth=1` | `TDEngine/sop/SOPTopology.luau` |
| `superformula` | `rows=14,cols=20,scale=4.5,m1=6,m2=6` | `TDEngine/sop/SOPPrimitives.luau` |
| `superquad` | `rows=14,cols=20,scale=4.5,m1=6,m2=6` | `TDEngine/sop/SOPPrimitives.luau` |
| `surfsect` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `sweep` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `switch` | `index=1` | `TDEngine/sop/SOPTopology.luau` |
| `text` | `radius=3` | `TDEngine/sop/SOPPrimitives.luau` |
| `texture` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `torus` | `majorRadius=4,minorRadius=1.4,rows=14,cols=20` | `TDEngine/sop/SOPPrimitives.luau` |
| `trace` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `trail` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `transform` | `tx=0,ty=0,tz=0,rx=0,ry=0,rz=0,sx=1,sy=1,sz=1` | `TDEngine/sop/SOPDeformers.luau` |
| `trim` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `tristrip` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |
| `tube` | `radius1=2,radius2=2,height=8,cols=18,rows=8` | `TDEngine/sop/SOPPrimitives.luau` |
| `twist` | `strength=35` | `TDEngine/sop/SOPDeformers.luau` |
| `vertex` | (passthrough / no params) | `TDEngine/sop/SOPDeformers.luau` |
| `wireframe` | (passthrough / no params) | `TDEngine/sop/SOPTopology.luau` |

#### POP (96 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `accumulate` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `analyze` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `attribute` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `attributecombine` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `attributeconvert` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `blend` | `weight=0.5` | `TDEngine/pop/POPTopology.luau` |
| `box` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `cache` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `cacheblend` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `cacheselect` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `chopto` | (passthrough / no params) | `TDEngine/pop/POPGenerators.luau` |
| `circle` | `count=48,radius=8` | `TDEngine/pop/POPGenerators.luau` |
| `connectivity` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `convert` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `copy` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `curve` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `datto` | (passthrough / no params) | `TDEngine/pop/POPGenerators.luau` |
| `delete` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `dimension` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `extrude` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `facet` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `feedback` | `targetOp=nil` | `TDEngine/pop/POPMathForces.luau` |
| `field` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `filein` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `forceradial` | `cx=0,cy=0,cz=0,strength=4,vortex=2,radius=20` | `TDEngine/pop/POPMathForces.luau` |
| `glsl` | `kernel=nil` | `TDEngine/pop/POPTopology.luau` |
| `glsladvanced` | `kernel=nil` | `TDEngine/pop/POPTopology.luau` |
| `glslcopy` | `kernel=nil` | `TDEngine/pop/POPTopology.luau` |
| `glslcreate` | `kernel=nil` | `TDEngine/pop/POPTopology.luau` |
| `glslselect` | `kernel=nil` | `TDEngine/pop/POPTopology.luau` |
| `grid` | `nx=12,ny=1,nz=12,sx=24,sy=4,sz=24` | `TDEngine/pop/POPGenerators.luau` |
| `group` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `histogram` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `importselect` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `in` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `limit` | `min=-15,max=15` | `TDEngine/pop/POPMathForces.luau` |
| `line` | `count=32,length=20` | `TDEngine/pop/POPGenerators.luau` |
| `linebreak` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `linedivide` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `linemetrics` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `lineresample` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `linesmooth` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `linethick` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `lookupattribute` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `lookupchannel` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `lookuptexture` | `span=24` | `TDEngine/pop/POPMathForces.luau` |
| `math` | `mult=1,add=0` | `TDEngine/pop/POPMathForces.luau` |
| `mathcombine` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `mathmix` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `merge` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `neighbor` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `noise` | `amp=2.5,period=6,speed=0.7` | `TDEngine/pop/POPMathForces.luau` |
| `normal` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `normalize` | `radius=10` | `TDEngine/pop/POPMathForces.luau` |
| `null` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `out` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `particle` | `count=120,gravity=-3,drag=0.96,turbulence=3.5,life=3,spread=4,speed=6` | `TDEngine/pop/POPMathForces.luau` |
| `pattern` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `phaser` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `plane` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `point` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `pointfilein` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `pointgenerator` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `polygonize` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `primitive` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `projection` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `proximity` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `quantize` | `step=1` | `TDEngine/pop/POPMathForces.luau` |
| `random` | `count=140,spread=16` | `TDEngine/pop/POPGenerators.luau` |
| `ray` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `rectangle` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `rerange` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `revolve` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `script` | `kernel=nil` | `TDEngine/pop/POPTopology.luau` |
| `select` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `skin` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `skindeform` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `sopto` | (passthrough / no params) | `TDEngine/pop/POPGenerators.luau` |
| `sort` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `sphere` | `count=140,radius=10` | `TDEngine/pop/POPGenerators.luau` |
| `sprinkle` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `subdivide` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `switch` | `index=1` | `TDEngine/pop/POPTopology.luau` |
| `text` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `texturemap` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `timefilter` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `topology` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `topto` | `stepX=8,stepY=8,widthStuds=24,heightStuds=14,depthAmp=4` | `TDEngine/pop/POPGenerators.luau` |
| `torus` | `rings=14,segs=14,majorRadius=8,minorRadius=2.5` | `TDEngine/pop/POPGenerators.luau` |
| `trace` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `trail` | `frames=6` | `TDEngine/pop/POPTopology.luau` |
| `transform` | `tx=0,ty=0,tz=0,ry=0,scale=1` | `TDEngine/pop/POPMathForces.luau` |
| `triangulate` | (passthrough / no params) | `TDEngine/pop/POPTopology.luau` |
| `trig` | (passthrough / no params) | `TDEngine/pop/POPMathForces.luau` |
| `tube` | `nx=8,ny=1,nz=8,sx=16,sy=4,sz=16` | `TDEngine/pop/POPGenerators.luau` |
| `twist` | `strength=20` | `TDEngine/pop/POPMathForces.luau` |

#### DAT (43 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `chopexecute` | `channel = 'chan1', threshold = 0.5, onOffToOn = nil, onOnToOff = nil, onValueChange = nil` | `TDEngine/TDDAT.luau` |
| `chopto` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `choptodat` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `clip` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `convert` | `splitChar = ','` | `TDEngine/TDDAT.luau` |
| `datexecute` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `error` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `evaluate` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `examine` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `execute` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `fifo` | `maxLines = 32` | `TDEngine/TDDAT.luau` |
| `in` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `info` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `insert` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `json` | `jsonText = '{}'` | `TDEngine/TDDAT.luau` |
| `keyboardin` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `lookup` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `mediafileinfo` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `merge` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `null` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `opexecute` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `opfind` | `family = ''` | `TDEngine/TDDAT.luau` |
| `out` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `panelexecute` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `parameter` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `parameterexecute` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `pargroupexecute` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `perform` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `popto` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `renderpick` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `reorder` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `script` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `select` | `rowStart = 1, rowEnd = 100, colStart = 1, colEnd = 100` | `TDEngine/TDDAT.luau` |
| `sopto` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `sort` | `col = 1, reverse = false, numeric = false` | `TDEngine/TDDAT.luau` |
| `substitute` | `before = '', after = ''` | `TDEngine/TDDAT.luau` |
| `switch` | `index = 1` | `TDEngine/TDDAT.luau` |
| `table` | `rows = {}` | `TDEngine/TDDAT.luau` |
| `text` | `text = ''` | `TDEngine/TDDAT.luau` |
| `transpose` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `web` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `webclient` | (passthrough / no params) | `TDEngine/TDDAT.luau` |
| `xml` | `xmlText = ''` | `TDEngine/TDDAT.luau` |

#### MAT (13 operators)

| Operator | Default Parameters (faders / sliders / inputs) | Source Module |
| :--- | :--- | :--- |
| `constant` | `color = {1, 1, 1}, transparency = 0` | `TDEngine/TDMAT.luau` |
| `depth` | `near = 1, far = 100` | `TDEngine/TDMAT.luau` |
| `glsl` | `color = {1, 1, 1}` | `TDEngine/TDMAT.luau` |
| `in` | (passthrough / no params) | `TDEngine/TDMAT.luau` |
| `line` | `color = {1, 1, 1}, width = 0.25` | `TDEngine/TDMAT.luau` |
| `null` | (passthrough / no params) | `TDEngine/TDMAT.luau` |
| `out` | (passthrough / no params) | `TDEngine/TDMAT.luau` |
| `pbr` | `color = {1, 1, 1}, emissiveColor = {0, 0, 0}, emissiveStrength = 0, transparency = 0, colorMapContent = nil, emissiveMaskConten...` | `TDEngine/TDMAT.luau` |
| `phong` | `color = {0.8, 0.8, 0.85}, reflectance = 0.25, transparency = 0` | `TDEngine/TDMAT.luau` |
| `pointsprite` | `color = {1, 1, 1}, size = 0.4` | `TDEngine/TDMAT.luau` |
| `select` | (passthrough / no params) | `TDEngine/TDMAT.luau` |
| `switch` | `index = 1` | `TDEngine/TDMAT.luau` |
| `wireframe` | `color = {0.4, 0.85, 1}, lineThickness = 0.06` | `TDEngine/TDMAT.luau` |

---

## 18. Appendix B: Complete 150 Built-in Laser Presets

Extracted directly from `src/Core/LaserPresets/meta.luau` (frame data stored in `Chunk_1.luau`..`Chunk_4.luau`).

### advanced (15 presets)

`meteor` (Meteor), `breathing` (Breathing), `flicker` (Flicker), `sparkle` (Sparkle), `firework` (Firework), `explosion` (Explosion), `stacking` (Stacking), `adv-lighthouse` (Lighthouse), `adv-morse` (Morse Code), `adv-glitch` (Glitch), `adv-heartbeat` (Heartbeat), `adv-lightning` (Lightning), `adv-confetti` (Confetti), `adv-phantom` (Phantom), `adv-vortex` (Vortex)

### ambient (12 presets)

`ambient-drift` (Drift), `ambient-glow` (Glow), `ambient-tide` (Tide), `ambient-mist` (Mist), `ambient-dawn` (Dawn), `ambient-dusk` (Dusk), `ambient-zen` (Zen), `ambient-forest` (Forest), `ambient-aurora` (Aurora), `ambient-clouds` (Clouds), `ambient-breeze` (Breeze), `ambient-embers` (Embers)

### celebration (12 presets)

`celeb-confetti` (Confetti), `celeb-fireworks` (Fireworks), `celeb-party` (Party), `celeb-birthday` (Birthday), `celeb-newyear` (New Year), `celeb-champagne` (Champagne), `celeb-streamers` (Streamers), `celeb-applause` (Applause), `celeb-fanfare` (Fanfare), `celeb-rave` (Rave), `celeb-disco` (Disco), `celeb-carnival` (Carnival)

### chase (8 presets)

`chase` (Chase), `chase-reverse` (Chase Reverse), `chase-comet` (Chase Comet), `chase-multi` (Chase Multi), `chase-ping-pong` (Chase Ping Pong), `chase-spread` (Chase Spread), `chase-cross` (Chase Cross), `chase-dual` (Chase Dual)

### color (12 presets)

`rainbow-cycle` (Rainbow Cycle), `color-wash` (Color Wash), `color-bounce` (Color Bounce), `color-fade` (Color Fade), `color-sunset` (Color Sunset), `color-ocean` (Color Ocean), `color-aurora` (Color Aurora), `color-fire` (Color Fire), `color-neon` (Color Neon), `color-pastel-sweep` (Color Pastel Sweep), `color-thermal` (Color Thermal), `color-christmas` (Color Christmas)

### geometric (12 presets)

`geo-circle` (Circle), `geo-diamond` (Diamond), `geo-triangle` (Triangle), `geo-square` (Square), `geo-hexagon` (Hexagon), `geo-star` (Star), `geo-cross` (Cross), `geo-spiral` (Spiral), `geo-fan` (Fan), `geo-arch` (Arch), `geo-symmetry` (Symmetry), `geo-zigzag` (Zigzag)

### motion (12 presets)

`motion-orbit` (Orbit), `motion-helix` (Helix), `motion-pendulum` (Pendulum), `motion-carousel` (Carousel), `motion-bounce` (Bounce), `motion-slingshot` (Slingshot), `motion-whirlpool` (Whirlpool), `motion-windmill` (Windmill), `motion-sway` (Sway), `motion-drift` (Drift), `motion-tumble` (Tumble), `motion-wave` (Wave)

### pattern (15 presets)

`strobe` (Strobe), `rand-individual` (Random Individual), `rand-fixture` (Random Fixture), `alternate` (Alternate), `center-out` (Center Out), `center-in` (Center In), `split` (Split), `collision` (Collision), `cascade` (Cascade), `twinkle` (Twinkle), `pattern-v` (V Pattern), `pattern-checker` (Checker), `pattern-scanner` (Scanner), `pattern-matrix` (Matrix), `pattern-knight-rider` (Knight Rider)

### rhythm (10 presets)

`rhythm-beat` (Beat), `rhythm-double` (Double Beat), `rhythm-half` (Half Time), `rhythm-swing` (Swing), `rhythm-gallop` (Gallop), `rhythm-build` (Build Up), `rhythm-drop` (Drop), `rhythm-stutter` (Stutter), `rhythm-march` (March), `rhythm-breakdown` (Breakdown)

### theatrical (10 presets)

`drama-spotlight` (Spotlight), `drama-sweep` (Sweep), `drama-reveal` (Reveal), `drama-blackout` (Blackout), `drama-thunder` (Thunder), `drama-curtain` (Curtain), `drama-encore` (Encore), `drama-overture` (Overture), `drama-crescendo` (Crescendo), `drama-silhouette` (Silhouette)

### transition (12 presets)

`trans-fade` (Fade), `trans-wipe` (Wipe), `trans-dissolve` (Dissolve), `trans-iris` (Iris), `trans-blinds` (Blinds), `trans-push` (Push), `trans-slide` (Slide), `trans-zoom` (Zoom), `trans-spin` (Spin), `trans-shatter` (Shatter), `trans-merge` (Merge), `trans-peel` (Peel)

### wave (20 presets)

`wave-up` (Wave Up), `wave-down` (Wave Down), `wave-in` (Wave In), `wave-out` (Wave Out), `wave-left` (Wave Left), `wave-right` (Wave Right), `wave-circular` (Wave Circular), `wave-spiral` (Wave Spiral), `wave-rainbow` (Wave Rainbow), `wave-sequential` (Wave Sequential), `wave-reverse` (Wave Reverse), `wave-random` (Wave Random), `wave-pulse` (Wave Pulse), `wave-sinusoidal` (Wave Sinusoidal), `wave-bounce` (Wave Bounce), `wave-zigzag` (Wave Zigzag), `wave-diamond` (Wave Diamond), `wave-figure8` (Wave Figure 8), `wave-sweep` (Wave Sweep), `wave-ripple` (Wave Ripple)

---

## 19. Appendix C: Complete 91-File Source Code Inventory

| File Path | Lines | Bytes |
| :--- | :---: | :---: |
| `src/Core/AddonCatalog.luau` | 515 | 40941 |
| `src/Core/Bootstrap.server.luau` | 76 | 2295 |
| `src/Core/DefaultShow.luau` | 749 | 56561 |
| `src/Core/FixtureSpecs.luau` | 934 | 37934 |
| `src/Core/LaserPresetCatalog.luau` | 340 | 10243 |
| `src/Core/LaserPresets/Chunk_1.luau` | 141 | 165023 |
| `src/Core/LaserPresets/Chunk_2.luau` | 300 | 159104 |
| `src/Core/LaserPresets/Chunk_3.luau` | 305 | 143757 |
| `src/Core/LaserPresets/Chunk_4.luau` | 25 | 64972 |
| `src/Core/LaserPresets/meta.luau` | 186 | 12236 |
| `src/Core/LocaleDocs.luau` | 622 | 120924 |
| `src/Core/LocaleDocsExtra.luau` | 307 | 45717 |
| `src/Core/LocaleExtra.luau` | 622 | 94764 |
| `src/Core/OmegaFX/Core/Settings.luau` | 9 | 249 |
| `src/Core/OmegaFX/FiringModule.luau` | 2095 | 60328 |
| `src/Core/OmegaFX/SequenceLayout.luau` | 271 | 8095 |
| `src/Core/Palette.luau` | 1306 | 45298 |
| `src/Core/PyroCatalog.luau` | 107 | 9306 |
| `src/Core/Theme.luau` | 133 | 4410 |
| `src/README.server.luau` | 43 | 2263 |
| `src/Stages/Main/Config/CustomFixtures.luau` | 6 | 239 |
| `src/Stages/Main/Config/Settings.luau` | 128 | 5177 |
| `src/Stages/Main/Rig/drones/Positions.luau` | 3866 | 62971 |
| `src/Stages/Main/Runtime/ConsoleApp/AppMain.client.luau` | 885 | 34724 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Addons.luau` | 2102 | 73008 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/AudioEngine.luau` | 826 | 27299 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/CamsEngine.luau` | 699 | 23876 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Canvas.luau` | 750 | 24783 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Cascade3DEditor.luau` | 1249 | 47952 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Cascade3DEngine.luau` | 525 | 16204 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/CrowdEngine.luau` | 239 | 7733 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Docs.luau` | 1924 | 73561 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/DroneEngine.luau` | 362 | 12247 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Editors.luau` | 6644 | 226145 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Effects.luau` | 1740 | 61531 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Encoders.luau` | 1674 | 58380 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Fixtures.luau` | 5338 | 175713 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/FluxImporter.luau` | 885 | 31509 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/GraphEngine.luau` | 770 | 23615 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Keybinds.luau` | 966 | 29691 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Locale.luau` | 1490 | 118148 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/MacrosEngine.luau` | 533 | 20209 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Modals.luau` | 1923 | 59031 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/NodeGraph.luau` | 1435 | 59534 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/PixelFrameEditor.luau` | 460 | 16076 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/PoolPickers.luau` | 1435 | 52102 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/ProTools.luau` | 1140 | 54411 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/PyroEngine.luau` | 848 | 30182 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Reducer.luau` | 365 | 10210 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/SecurityAndCommands.luau` | 385 | 16186 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Shell.luau` | 3746 | 128629 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/State.luau` | 1295 | 39236 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Steps.luau` | 361 | 10678 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine.luau` | 39 | 1191 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPAudioDSP.luau` | 172 | 8409 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPBase.luau` | 41 | 1870 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPGenerators.luau` | 89 | 8536 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPMathControl.luau` | 144 | 12891 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/chop/CHOPRouting.luau` | 27 | 6451 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPBase.luau` | 31 | 2095 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPGenerators.luau` | 20 | 5611 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPMathForces.luau` | 23 | 6115 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/pop/POPTopology.luau` | 17 | 2873 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPBase.luau` | 55 | 2939 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPDeformers.luau` | 46 | 4798 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPPrimitives.luau` | 42 | 9942 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/sop/SOPTopology.luau` | 20 | 6016 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCHOP.luau` | 9 | 348 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDColors.luau` | 105 | 3266 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCOMP.luau` | 287 | 13247 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDCore.luau` | 234 | 8081 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDDAT.luau` | 221 | 8927 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDMAT.luau` | 80 | 5297 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDOperatorRegistry.luau` | 28 | 1317 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDPalettePresets.luau` | 171 | 9294 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDParallel.luau` | 44 | 1658 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDPOP.luau` | 8 | 302 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDSOP.luau` | 8 | 299 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/TDTOP.luau` | 10 | 433 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPBase.luau` | 183 | 7645 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPColor.luau` | 270 | 15787 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPComposite.luau` | 114 | 7436 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPFilters.luau` | 236 | 14161 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPGenerators.luau` | 372 | 19497 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPPaletteFilters.luau` | 171 | 10373 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDEngine/top/TOPTransform.luau` | 436 | 19745 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDParallelWorker.client.luau` | 81 | 2382 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/TDRuntime.luau` | 820 | 29374 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Timecode.luau` | 478 | 14697 |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/Window.luau` | 7144 | 270705 |
| `src/Stages/Main/Runtime/ServerHost.luau` | 2996 | 106182 |
| **Total (91 files)** | **71352** | **3365600** |
