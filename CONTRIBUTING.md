# Contributing to Blur v1

Thank you for contributing to Blur v1.

## License Terms

Blur v1 is licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
By submitting a pull request or patch to this repository, you agree that your
contributions are licensed under the same GPL-3.0 terms (inbound = outbound).

## Guidelines

1. Keep all Luau code unobfuscated, readable, and clearly commented.
2. Keep user-editable configuration (`Stages/Main/Config/Settings.luau`) and
   rig data separated from updatable core modules so upgrades do not wipe
   patched fixtures or saved showfiles.
3. Do not include `loadstring()`, `require(assetId)` loaders, webhooks,
   tokens, passwords, or private Roblox Asset IDs in commits.
4. Keep `DOCS.md` aligned with any engine, command, or rig path changes.
5. Test changes in Roblox Studio (including `Local Server -> 2 Players` for
   multiplayer, camera, glowstick, and permission changes) and note what you
   verified in your pull request description.
