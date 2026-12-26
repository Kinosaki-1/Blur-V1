# Blur v1

Free, unobfuscated, open-source stage lighting and live show control suite for Roblox Studio, released under the **GNU General Public License v3.0 (GPL-3.0)**.

Copyright (C) 2026 Kinosaki (Kinosaki-1)

## Highlights

- **Fixtures & Auto-Detection:** Moving profiles, washes, PARs, blinders, strobes, LED pixel bars/matrices, displays, modular `use`-folder specs, and automatic Reducer light batching.
- **Programmer & Effects:** Multi-group selection, `Blurtricks`, `Align`, `Park`, `Freeze`, `Blind`, `Stomp`, `MIB`, `Oops`, waveform effects, steps, playbacks, timecode, and macros.
- **Interactive Onboarding & Lessons:** Client-only 11-language starter walkthrough, smooth `UIStroke` guidance, startup dependency checker, and **45 interactive Lessons** built into `Tools -> Lessons`.
- **Lasers:** 150 built-in presets across 12 categories with pooled `Beam` rendering (`rays`, `sheet`, `hybrid`).
- **Pyro & Fireworks:** 21 pyro presets (including Wavo FX), 14 firework presets, and 9 OmegaFX sequence modes.
- **Visual Node Engine:** 7-family TouchDesigner-inspired graph (`COMP`, `TOP`, `CHOP`, `SOP`, `POP`, `DAT`, `MAT`, 513 registered operators in registry) with cycle detection and 5 display mapping modes.
- **Stage Hardware:** Chain hoists, festival drone swarms, crowd glowstick `Tool` sync (11 effects/sweeps), and Broadcast Cams with respawn camera restoration.
- **Console & Security:** 16x8 modular grid, 12 languages, Lighting baseline restore, DataStore 4 MB / 50-char guards, `;` command prefix, role-based access control, `Rig.security` barriers, and Flux-to-Blur importer.

## Repository Structure

```text
Blur-V1/
├── LICENSE         # Official GNU General Public License v3.0
├── NOTICE          # Copyright, GPL-3.0, and bundled asset notices
├── CONTRIBUTING.md # Contribution guidelines (GPL-3.0 inbound=outbound)
├── README.md       # Project overview
├── PARTS.md        # Modular parts guide (what can be removed cleanly)
├── DOCS.md         # Complete setup, architecture, API, and tester guide
└── src/            # All 93 exported Luau source files from Workspace.Blur
```

## Community & Support

Join the official Blur Discord server for help, showfiles, updates, and bug reports:

- **Discord:** https://discord.gg/FH6RyHj5S9

## Documentation

Read **[DOCS.md](DOCS.md)** for Quick Setup, architecture, fixture specs, module APIs, command reference, DataStore limits, known code gaps, and tester workflows.

## Notes on Bundled Roblox Assets

This repository tracks the Luau source code and documentation. Binary Roblox instances (3D models, particle textures, and the 136 tiny `Core/OmegaFX/Effects` preset `ModuleScript` entries) live in the distributed Roblox model.

## License

Blur v1 is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License** as published by the Free Software Foundation, either version 3 of the License, or any later version. See [LICENSE](LICENSE) for full details.
