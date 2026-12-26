# Parts

Blur can be split like lego. The core always stays. Each part below can be deleted in Studio, and the console hides whatever belonged to it. Put the files back and it returns.

Open Control -> Modules in the console to see what is installed. A part with only some of its files shows as incomplete, with the names of the missing files.

There is nothing to switch on or off. A part counts as installed when all of its files are there, also the shared ones it needs. The list is in `src/Core/Parts.luau`.

`Modules/` means `Stages.Main.Runtime.ConsoleApp.Modules`.

| Part | id | Delete these | Windows | Rig folders | Scripts |
|---|---|---|---|---|---|
| Laser presets | `lasers` | `Core/LaserPresetCatalog`, `Core/LaserPresets` | - | - | 555 KB |
| Node visuals | `visuals` | `Modules/TDRuntime`, `Modules/TDEngine`, `Modules/TDParallelWorker` | - | - | 259 KB |
| Pyro and fireworks | `pyro` | `Modules/PyroEngine`, `Core/PyroCatalog`, `Core/OmegaFX`, `Core/PyroTemplates` | pyro, firework | pyro, fireworks | 108 KB |
| Cameras | `cams` | `Modules/CamsEngine` | cams | cams | 24 KB |
| Drones | `drones` | `Modules/DroneEngine` | drones | drones | 12 KB |
| Glowsticks | `crowd` | `Modules/CrowdEngine` | crowd | - | 8 KB |
| Audio | `audio` | `Modules/AudioEngine` | songs, audio, filter | main/speakers | 27 KB |
| Macros | `macros` | `Modules/MacrosEngine` | macros | - | 20 KB |
| 3D effects | `cascade` | `Modules/Cascade3DEngine`, `Modules/Cascade3DEditor` | - | - | 64 KB |
| Pixel editor | `pixel` | `Modules/PixelFrameEditor` | - | - | 16 KB |
| Flux importer | `flux` | `Modules/FluxImporter` | - | - | 32 KB |
| Tutorial and lessons | `tutorial` | `Modules/TutorialEngine`, `Modules/TutorialLessons` | - | - | 97 KB |
| Built-in manual | `docs` | `Modules/Docs`, `Core/LocaleDocs`, `Core/LocaleDocsExtra` | - | - | 240 KB |
| Extra translations | `locale` | `Core/LocaleExtra` | - | - | 95 KB |

`Modules/NodeGraph` is used by visuals, audio and macros. Only delete it when all three are gone.

The Rig folders can be emptied or deleted, both is safe.

With more than one stage, a part has to be in all of them to count as installed.

## What happens when a part is missing

- Its windows are gone from the "new window" menu, and its entries are gone from the other menus.
- The starter show and the auto-builder leave out its windows and slots.
- Saved shows are never changed. A window of a missing part says "not installed" and works again once the part is back.
- Lessons about it are hidden.

## Adding a new part

1. Load the module in `AppMain` with `FindFirstChild`, like the other engines there, so Blur starts without it.
2. Check that the engine exists before using it (`if shared.myEngine then`).
3. Add it to the list in `src/Core/Parts.luau`. It then shows up on the Modules screen too.

In the code, `common.parts.has('pyro')` tells you if a part is installed.
