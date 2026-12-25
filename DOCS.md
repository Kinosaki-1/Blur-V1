# Blur v1 Documentation

Complete guide and technical reference for **Blur v1** (GNU GPL-3.0), verified directly against the exported Luau source code under `src/`.

Copyright (C) 2026 Kinosaki (Kinosaki-1)

---

## 1. Quick Setup

1. Place the `Blur` kit model in `Workspace`.
2. Edit [Settings.luau](src/Stages/Main/Config/Settings.luau) before running or publishing:
   - `AUTH_METHODS`: any combination of `"public"`, `"users"`, `"group"`, `"gamepass"`, `"asset"`.
   - `ALLOWED_USERS`: usernames or numeric `UserId` values (when `"users"` is enabled).
   - `HARDCODED_ROLES`: built-in preset strings (`"Full Control"`, `"Lighting Op"`, `"Laser Op"`, `"Display / VJ"`, `"Pyro Tech"`, `"Broadcast / Director"`) or custom `{ role, fullControl, scopes, can }` tables.
   - `GROUP_ID`, `GROUP_MIN_RANK`, `GAMEPASS_ID`, `ASSET_ID`, `KICK_ON_TAMPER`.
   - `SHOW_NAME` (default `"Show"`), `SHOW_AUTOSAVE` (default `false`), `SHOW_EDITORS`.
   - `ENABLE_BEAMS` (`true`), `INDIVIDUAL_RAYCAST` (`false`), `ENABLE_REDUCER` (`true`).
   - `WALLPAPER_ASSET`, `WALLPAPER_TRANSPARENCY` (`0.65`), `START_DOCKED` (`false`).
   - `DEFAULT_LOCALE` (default `"en"`).
3. Arrange numbered fixture models inside `Workspace.Blur.Stages.Main.Rig`:
   - `main`, `hoist`, `pyro`, `fireworks`, `cams`, `speakers`, `drones`, `security`.
4. To test DataStore showfile persistence in Studio, enable **Game Settings > Security > Enable Studio Access to API Services**.
5. Press **Play (F5)** and click the Blur console panel to boot.

> Note: The server/game owner automatically receives Full Control regardless of `AUTH_METHODS`.

> Code note: In `Settings.luau`, the Luau type alias `LocaleCode` currently lists `"en" | "es" | "fr" | "de" | "pt"`, while `Locale.luau` actually supports **11** languages (`en`, `es`, `ru`, `hi`, `ro`, `zh`, `pt`, `de`, `tr`, `id`, `nl`).

---

## 2. Project Architecture

All 91 exported Luau source files live under `src/`:

| Area | Files | Role |
| :--- | :--- | :--- |
| `src/README.server.luau` | 1 | In-Studio GPL-3.0 header script |
| `src/Core/` | 11 | `Bootstrap.server.luau`, `Theme.luau`, `Palette.luau`, `FixtureSpecs.luau`, `DefaultShow.luau`, `AddonCatalog.luau`, `PyroCatalog.luau`, `LaserPresetCatalog.luau`, `LocaleExtra.luau`, `LocaleDocs.luau`, `LocaleDocsExtra.luau` |
| `src/Core/LaserPresets/` | 5 | `meta.luau` + `Chunk_1.luau`..`Chunk_4.luau` (150 built-in presets) |
| `src/Core/OmegaFX/` | 3 | `FiringModule.luau`, `SequenceLayout.luau`, `Core/Settings.luau` |
| `src/Stages/Main/Config/` | 2 | User-editable `Settings.luau` and `CustomFixtures.luau` |
| `src/Stages/Main/Rig/drones/` | 1 | `Positions.luau` formation coordinates |
| `src/Stages/Main/Runtime/` | 1 | `ServerHost.luau` (remotes, state, DataStore, hoist loop, server commands) |
| `src/Stages/Main/Runtime/ConsoleApp/` | 1 | `AppMain.client.luau` (client bootstrap and console wiring) |
| `src/Stages/Main/Runtime/ConsoleApp/Modules/` | 66 | Console UI, pools, engines, importers, editors, and `TDEngine/` (32 submodules) |

> Binary Roblox instances (3D models, particle textures, and the 136 tiny `Core/OmegaFX/Effects` preset `ModuleScript` entries) are distributed inside the Roblox model rather than tracked in git.

### Boot & Networking Flow

1. `Core/Bootstrap.server.luau` sets `SoundService.DefaultListenerLocation = Enum.ListenerLocation.Character`.
2. When `workspace.StreamingEnabled` is true, it sets `ModelStreamingMode = Enum.ModelStreamingMode.Persistent` on every `Model` under each stage's `Rig`.
3. It hides physical camera placeholder parts inside `Rig.cams` (`Transparency = 1`, non-collidable, non-queryable).
4. It tags each stage (`BlurStage_N`) and client app (`BlurApp_N`) and starts `Stages.<Stage>.Runtime.ServerHost.start(version, index)`.
5. Server/client communication runs through `kitFolder.Net` (`remotes` in `ServerHost.luau`) carrying actions such as showfile management, faders/BPM/blackout, hoists, roles, and addon states (`audio`, `beamTexture`, `command`, `drones`, `firework`, `fireworks`, `gif`, `laser`, `pyro`, `settings`, `tdvisual`).

---

## 3. Fixture Auto-Detection & Rig Paths

`Core/FixtureSpecs.luau` defines how Blur inspects numbered models inside `Rig` via their `use` folder structure (`use/lamp`, `use/lamps/beam`, `use/lamps/gobo`, `use/pan`, `use/tilt`, `use/motors/pan`, `use/motors/tilt`, `use/spin`, `use/pixels/1`, `use/pixels/2`, `use/pixels/3`, etc.).

### Registered Spec Categories & Helpers

- **Profiles (`makeProfileDef`):** `profile`, `bad boy`, `mac viper profile`, `MAC_Viper_XIP_Roblox`, `Martin MAC Viper Profile`, `Maverick Silens 2X Profile`, `Maverick Storm 4 Profile`, `Ayrton Cobra`, `Robe MegaPointe`, `rush mh 7`, `sl-600`, `Profile Big asss ` (supports `dim`, `shutter`, `color`, `wheel` [`beam`/`gobo`], `iris` 5-100, `gobo` 0-15, `gobo spin` -100..100, `zoom` default 25, `pan` -270..270, `tilt` -125..125, `spin`).
- **Washes (`makeWashDef`):** `wash`, `mac aura xb`, `rush mh 6`, `Ilumipod_ML_Roblox` (`dim`, `shutter`, `color`, `zoom` default 50, `pan` -270..270, `tilt` -115..115).
- **PARs (`makeParDef`):** `par`, `freedom par`, `z100`.
- **Pixel Bars & Blinders (`makePixelBarDef`):** `blinder`, `blinder 1/2/4/8`, `color force`, `color force 12/48`, `colorsun`, `line`, `line 2/4/8`, `patt`, `shocker 2/4`.
- **Tilt Pixels (`makeTiltPixelDef`):** `tilt pixel`, `GLP_X4_Bar_20_Roblox`.
- **Static Pixels (`makeStaticPixel`):** `Astera Helios`.
- **Direct Named Specs:** `atomic`, `jdc1`, `q7`, `magic blade`, `magic panel`, `follow spotlight`, `display`, `laser`, `hoist`, `pyro`, `fireworks`, `drones`, `speakers`.
- **Additional Modular Models:** `Beam Bar 8`, `Beam Spot`, `Par Classic`, `LED Line`, `Pixel Bar 3Cell`, `Pixel Bar 4Cell`, `Pixel Bar 6Cell`, `Pixel Bar 8Cell`, `Pixel Bar 10Cell`, `Pixel Bar 12Cell`, `Pixel Bar 16Cell`.

### Performance Reducer

`Modules/Reducer.luau` batches dense pixel `SpotLight` groups when `ENABLE_REDUCER = true` (toggleable in Settings and About).

---

## 4. Console Windows, Pools & Controls

The console uses a modular **16x8 page grid** with tabs, monochrome theming (`Core/Theme.luau`, `BuilderSans` and `RobotoMono` fonts), and **11 languages** (`Core/Locale*.luau` + `Modules/Locale.luau`): `en`, `es`, `ru`, `hi`, `ro`, `zh`, `pt`, `de`, `tr`, `id`, `nl`.

### Window Types (`Modules/Window.luau`)

- **Fixture & Programmer:** `group`, `intensity`, `color`, `spectrum`, `position`, `iris`, `gobo`, `texture`, `blurtricks` / `matricks`, `fixtureSheet`, `follow`.
- **Effects & Playback:** `effect`, `step`, `fader`, `playback`, `bpm`, `clock`, `timecode`, `macros`, `commands`.
- **Lasers & Visuals:** `laserPreset`, `laserLC`, `laserFrames`, `quickLaser`, `gif`, `pixelFrames`, `cascade3d`, `DisplayGroup`, `GifSource`, `ShapeDecal`, `Composite`, `Transform`, `Level`.
- **Audio:** `songs`, `audio`, `filter`, `AudioAnalyze`, `AudioTrigger`.
- **Stage Hardware & Crowd:** `hoist`, `pyro`, `firework`, `drones`, `cams`, `crowd`.

### Popup Dismissal & Utilities

- `Modules/Modals.luau` includes `outsideCloseCatcher` with a `0.08s` opening-click guard so left- and right-clicking outside closes transient popups cleanly.
- `Modules/ProTools.luau` provides:
  - `openAtmosphereModal` (captures original Roblox `Lighting` baseline and includes **Restore Original Lighting**).
  - `openPatchSheet`, `openAimModal`, `aimSelectionsAtPoint`.
  - `autoBuildStarterShow`, `openScreenLockModal`, `openCommandPalette`, `mountPerfHud`, `openStudioAiBuilder`.

---

## 5. Subsystems Deep Dive

### 5.1 Lasers (`LaserPresetCatalog.luau`, `Fixtures.luau`)

- **Built-in Library:** **150 presets** split across `LaserPresets/Chunk_1.luau`..`Chunk_4.luau` with index `meta.luau` across 12 categories: `wave`, `chase`, `pattern`, `color`, `advanced`, `geometric`, `rhythm`, `theatrical`, `ambient`, `motion`, `transition`, `celebration`.
- **Encoding:** Compact per-frame string format supporting `on`, `trans` (`t`), `emission` (`e`), `width` (`w`), hex `color` (`c`), and inline `pan`/`tilt` (`p`/`l`) across 15 source slots (resampled smoothly to target beam counts via `sampleFrameSlot` and `toFrameEditorData`).
- **Rendering:** Uses pooled `Beam` instances (`FaceCamera` support and `rays`, `sheet`, `hybrid` mode handling in `Fixtures.luau`).
- **Known Gap:** `Fixtures.luau` does not currently contain a `Rig.security` raycast exclusion check, so laser beams do not explicitly filter out `Rig.security` barrier parts.

### 5.2 Pyro & Fireworks (`Core/PyroCatalog.luau`, `Modules/PyroEngine.luau`, `Core/OmegaFX/`)

- **Pyro Presets (21 total):**
  - *Flames (4):* `wavo_fire`, `wavo_tall_flame`, `wavo_flame_bar`, `bulb_fire`.
  - *Cryo & Atmosphere (6):* `wavo_co2`, `wavo_eco2_jet`, `wavo_geyser`, `wavo_haze`, `wavo_fog`, `bubbles`.
  - *Sparks & Confetti (5):* `cold_spark`, `stage_sparks`, `confetti`, `streamers`, `powder`.
  - *Mines & Comets (6):* `cone_mine`, `crackle_mine`, `spark_comet`, `big_boy_mine`, `spark_lines`, `fw_line`.
- **Firework Presets (14 total):** `big_shell`, `small_shell`, `drop_shell`, `dot_shell`, `bomb_shell`, `gold_willow`, `blue_peony`, `crimson_chry`, `saturn_ring`, `heart_burst`, `star_burst`, `spiral_gal`, `palm_tree`, `rainbow_fin` (shapes: `sphere`, `double_ring`, `heart`, `star`, `spiral`, `palm`).
- **OmegaFX Sequences (9 total):** `Left to Right`, `Right to Left`, `Outwards In`, `Shifted Out-In`, `Center Out`, `Shifted Center-Out`, `Odd First`, `Even First`, `Random`. Effects are dynamically scanned from `Core/OmegaFX/Effects/{Aerial,Comet,Mine}/Omega`.

### 5.3 Visual Node Engine (`Modules/TDEngine/`, `Modules/TDRuntime.luau`, `Modules/NodeGraph.luau`)

A TouchDesigner-inspired 7-family node graph engine (`COMP`, `TOP`, `CHOP`, `SOP`, `POP`, `DAT`, `MAT`).

- **Registry Summary (`TDOperatorRegistry.luau`):**
  - `totalOperators`: 665
  - `achievableOperators`: 486
  - `registeredTotal`: **513** (`COMP`: 35, `TOP`: 114, `CHOP`: 105, `SOP`: 107, `POP`: 96, `DAT`: 43, `MAT`: 13)
  - Note: Many operators are registered dynamically in table loops inside the family modules (`TDCOMP`, `TDDAT`, `TDMAT`, `CHOP*`, `POP*`, `SOP*`, `TOP*`).
- **Cycle Protection:** `TDRuntime.luau` checks `Cycle(fromId, toId)` before evaluating links to guard against feedback-loop recursion.
- **Display Mapping Modes (5):** `stageUnfold`, `spatialSlice`, `cylindrical`, `perWall`, `fitEach`.

### 5.4 Broadcast Cams (`Modules/CamsEngine.luau`)

- Public API: `getCameraList`, `getFocusPoints`, `findCamByName`, `getState`, `getCurrentCFrame`, `setWatching`, `triggerCue`, `applyPatch`, `init`.
- Physical camera models under `Rig.cams` are automatically hidden at boot by `Bootstrap.server.luau`.
- Hooks `CharacterAdded` to restore the player's camera view cleanly after respawn/reset.

### 5.5 Crowd Glowsticks (`Modules/CrowdEngine.luau`)

- Uses an inventory `Tool` approach (`CanBeDropped = false`) placed in `Backpack`.
- Public API: `getState`, `applyState`, `init`.
- **11 Built-in Effects/Sweeps:** `solid`, `sine`, `hold`, `sweep_td`, `sweep_dt`, `sweep_rl`, `sweep_lr`, `sweep_bl_tr`, `sweep_tr_bl`, `sweep_tl_br`, `sweep_br_tl`.

### 5.6 Festival Drones (`Modules/DroneEngine.luau`, `Rig/drones/Positions.luau`)

- Public API: `getFormationNames`, `launchGrid`, `morphTo`, `returnHome`, `emergencyCut`, `setPyro`, `applyRemote`, `getState`, `init`.

### 5.7 Macros (`Modules/MacrosEngine.luau`)

- Public API: `init`, `isRunning`, `stop`, `run`, `runByName`, `openEditor`.

### 5.8 Flux-to-Blur Importer (`Modules/FluxImporter.luau`)

- Public API: `init`, `findFluxRoot`, `scan`, `runImport`, `openImportModal`.
- Scans and converts existing Flux rig/show data inside the place into Blur v1 structures.

### 5.9 Commands, Roles & `Rig.security` (`Modules/SecurityAndCommands.luau`, `ServerHost.luau`)

- **Command Prefix:** `;` (primary, also hooked into `TextChatService.SendingMessage`). `:` is still accepted for backwards compatibility.
- **Default Role Hierarchy:**
  - `Owner` (rank `100`, `[OWNER]`)
  - `Admin` (rank `80`, `[ADMIN]`)
  - `Lighting Op` (rank `60`, `[OP]`)
  - `VIP` (rank `30`, `[VIP]`)
  - `Guest` (rank `0`)
  - Supports manual user assignment, Gamepass ID auto-assign, and Group ID + minimum rank auto-assign.
- **`Rig.security` Barriers:** Any `BasePart` placed inside `Rig.security` (or `Workspace.Security`) becomes a rank-gated collision barrier with optional `opaque` local privacy (`LocalTransparencyModifier`).

#### Built-in Commands

| Command | Executed On | Behavior |
| :--- | :--- | :--- |
| `;fly` / `;unfly` | Client | Toggle/disable flight (`WASD`, `E`/`Space`, `Q`) |
| `;noclip` / `;clip` | Client | Toggle/disable character noclip |
| `;blackout` | Client -> Server | Toggle blackout and broadcast state |
| `;bpm <20..300>` | Client -> Server | Set master BPM |
| `;cam <name>` | Client | Switch to watching named camera cue (cut, FOV 70) |
| `;macro <name>` | Client | Run macro by name |
| `;announce <msg>` / `;h <msg>` | Server | Broadcast top banner to all clients |
| `;kick <player>` | Server | Kick target player (cannot kick self) |
| `;bring <player>` | Server | Teleport target to operator |
| `;tp <player>` / `;to <player>` | Server | Teleport operator to target |
| `;respawn [player]` / `;re [player]` | Server | Reload character (defaults to self) |
| `;god [player]` | Server | Set `MaxHealth` and `Health` to `math.huge` |
| `;speed <4..120>` | Server | Set operator `WalkSpeed` (clamped 4..120) |
| `;lockserver` / `;unlockserver` | Client forward only | Forwarded by `SecurityAndCommands.luau`, not currently implemented in `ServerHost.luau` |

---

## 6. Persistence & DataStore Limits (`ServerHost.luau`)

- Primary DataStore: `blur_v1_showfiles` (scope `'showfiles'`).
- Auxiliary stores referenced: `blur_v1_showfiles_legacy` (scope `'showfiles'`), `blur_v1_tdcache`, and `flux kit` (for legacy Flux import).
- Key names are clamped to **50 characters** (`:sub(1, 50)`).
- Before `SetAsync`, `ServerHost.luau`:
  1. Iteratively trims oldest `payload.history` snapshots until encoded JSON is under `3,200,000` bytes.
  2. If still above Roblox's `4,194,304`-byte (4 MB) limit, clears `payload.history` and re-checks.
  3. If still above `4,194,304` bytes, logs a warning and returns `false` instead of silently failing.
  4. Wraps DataStore calls in `pcall()`.
- Server actions exposed via `ServerHost.luau` include: `save`, `quickSave`, `switchShowfile`, `deleteShowfile`, `listShowfiles`, `exportShowfile`, `importShowfile`, `clearShowData`, `listHistory`, `restoreHistory`, `toggleAutosave`, `setAutosaveInterval`, `loadTDCache`, `saveTDCache`, `inspectFlux`, `setRole`.

---

## 7. Tester Workflow Summary

1. **Basic Patch & Lighting Check:** Open **Select Fixtures**, pick a fixture group (e.g., PARs or Profiles), raise **Dim**, confirm **Shutter** is open (`100`), adjust color via **Spectrum** or color presets, and save a **Group**.
2. **Effects, Steps & Playback:** Apply a waveform **Effect** to a group, record a **Step** or **Cue** into **Playback**, test the playback fader and flash (`FL`), and toggle `;blackout` / `;bpm 128`.
3. **Hardware & Atmosphere:** Test **Hoist** (`Raise` / `Lower` / `Home`), **Pyro** (`wavo_fire`, `cold_spark`, etc.), **Fireworks** / **OmegaFX**, **Drones** (`Launch` / `Morph` / `Return Home`), **Broadcast Cams** (watch + reset character to verify camera recovery), and **Crowd** glowstick `Tool` (equip, unequip, respawn, sweeps).
4. **Lighting Baseline & Popups:** Switch lighting mood in Atmosphere Presets, click **Restore Original Lighting**, and verify left/right outside-click closes transient popups without dismissing them on the opening click.
5. **Persistence & Multiplayer:** With Studio API Services enabled, save a showfile, stop and restart Play to confirm reload, then test key interactions in **Local Server -> 2 Players**.

---

## 8. License

Blur v1 is free software licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
See [LICENSE](LICENSE) and [NOTICE](NOTICE) for full terms. All code remains unobfuscated and open source.
