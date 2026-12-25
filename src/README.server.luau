--[[
  ____  _     _   _ ____          _ 
 | __ )| |   | | | |  _ \  __   _/ |
 |  _ \| |   | | | | |_) | \ \ / / |
 | |_) | |___| |_| |  _ <   \ V /| |
 |____/|_____|\___/|_| \_\   \_/ |_|

  welcome to BLUR v1 !!

  so basically here is the thing , blur v1 is a 100% free and open-source
  stage lighting and live show console for roblox under GNU GPL-3.0 , no
  obfuscation , no paywalls , no gatekeeping , open any script and learn
  how the whole thing works or fork it and build your own stuff on top of it

  quick map so you dont get lost when looking through the folders :
    1. Core/                     -> shared colors, icons, drag helpers, fixture specs,
                                    laser presets, pyro/omega fireworks, and all 11 languages
    2. Stages/Main/Config/       -> Settings (whitelist, autosave, defaults) & CustomFixtures
    3. Stages/Main/Rig/          -> drop your numbered models (1, 2, 3...) in main, hoist,
                                    pyro, fireworks, drones, speakers, or security
    4. Stages/Main/Runtime/      -> ServerHost (server brain + datastore + sync) and
                                    ConsoleApp (AppMain + all the UI & engines in Modules/)

  every single file in here has a short note at the top explaining what it does
  and how it plugs into the rest of the kit , so jump right in and have fun with it

  =============================================================================
  LICENSE - GNU General Public License v3.0 (GPL-3.0)
  BLUR v1 - Open-Source Stage Lighting & Live Show Control Suite for Roblox
  Copyright (C) 2026 Kinosaki (Kinosaki-1)

  This program is free software: you can redistribute it and/or modify it under
  the terms of the GNU General Public License as published by the Free Software
  Foundation, either version 3 of the License, or (at your option) any later
  version.

  This program is distributed in the hope that it will be useful, but WITHOUT
  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
  FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

  Full license & source: https://github.com/Kinosaki-1/Blur-V1
  =============================================================================
]]
