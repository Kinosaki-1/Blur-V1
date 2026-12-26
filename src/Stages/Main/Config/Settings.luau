--!strict
--[[
  =============================================================================
  BLUR v1 - STAGE SETTINGS (EDIT THIS BEFORE RUNNING OR PUBLISHING)
  =============================================================================
  QUICK SETUP CHECKLIST:
    1. Place stage fixtures in Stages > Main > Rig (main, hoist, pyro, fireworks, cams, speakers, drones, security).
    2. Configure AUTH_METHODS & ALLOWED_USERS / HARDCODED_ROLES below.
    3. Enable Game Settings > Security > Enable Studio Access to API Services for DataStore saves.
    4. Press Play (F5) and click the Blur console panel to begin.

  HOW WHITELIST & ROLES WORK:
  1. The Game/Server Owner ALWAYS gets Full Control automatically.
  2. Set AUTH_METHODS to control who can open the Blur Console:
       { "public" }    -> Everyone who joins can use Blur
       { "users" }     -> Only people in ALLOWED_USERS or HARDCODED_ROLES
       { "group" }     -> Anyone in Roblox Group >= GROUP_MIN_RANK
       { "gamepass" }  -> Anyone owning GAMEPASS_ID
       { "asset" }     -> Anyone owning ASSET_ID
     (You can combine multiple, e.g. { "users", "group" })
  3. Add friends/operators in ALLOWED_USERS using Usernames OR UserIds:
       { "RobloxName", 123456789 }
  4. Give specific permissions in HARDCODED_ROLES (anyone listed here is
     automatically whitelisted too when "users" is enabled!).
     Built-in role names you can copy-paste:
       "Full Control"         -> Everything enabled
       "Lighting Op"          -> Lights + Blackout + Layout + Record
       "Laser Op"             -> Lasers + Layout + Record
       "Display / VJ"         -> Displays / Visuals + Layout
       "Pyro Tech"            -> Pyro + Fireworks + Hoists + Layout
       "Broadcast / Director" -> Cams + Layout
  =============================================================================
]]

type AuthMethod = "public" | "users" | "group" | "gamepass" | "asset"
type PlayerRef  = number | string
type LocaleCode = "en" | "es" | "fr" | "de" | "pt" | "ru" | "hi" | "ro" | "zh" | "tr" | "id" | "nl"

-- STEP 1: Choose how people get access ("public", "users", "group", "gamepass", "asset")
local AUTH_METHODS: { AuthMethod } = { "users" }

-- STEP 2: List allowed Usernames or numeric UserIds (when "users" is in AUTH_METHODS)
local ALLOWED_USERS: { PlayerRef } = {
	"Player1",
	"johangothisidbanned",
	-- Example by Username: "FriendName",
	-- Example by UserId:   123456789,
}

-- STEP 3 (Optional): Assign built-in or custom roles by Username or UserId
-- Tip: You can use a simple role name string OR a detailed table!
local HARDCODED_ROLES: { [PlayerRef]: any } = {
	["johangothisidbanned"] = { role = "Full Control", fullControl = true, isOwner = true },

	-- EXAMPLE 1 (Simple built-in preset string):
	-- ["FriendUsername"] = "Lighting Op",
	-- [123456789]        = "Laser Op",

	-- EXAMPLE 2 (Custom scopes & permissions):
	-- ["StageTechName"] = {
	--     role = "Custom Tech",
	--     fullControl = false,
	--     scopes = { lights = true, lasers = false, display = true, hoists = false, pyro = false, cams = true },
	--     can    = { manageWhitelist = false, changeClock = false, blackout = true, editLayout = true, showfile = false, record = false },
	-- },
}

-- STEP 4 (Optional): Group / Gamepass / Asset access (used if enabled in AUTH_METHODS)
local GROUP_ID                     = 0 -- Your Roblox Group ID
local GROUP_MIN_RANK               = 0 -- Minimum group rank (0..255)
local GAMEPASS_ID                  = 0 -- Roblox Gamepass ID
local ASSET_ID                     = 0 -- Roblox Asset/Shirt/Model ID
local KICK_ON_TAMPER               = true -- Kick players who fire admin remotes without access

-- STEP 5: Showfile, Beams, Canvas & Language
local SHOW_NAME                    = "Show" -- DataStore key for this stage's saved showfile
local SHOW_AUTOSAVE                = false -- true = auto-save showfile periodically
local SHOW_EDITORS: { PlayerRef }  = { "Player1", "johangothisidbanned" }

local ENABLE_BEAMS                 = true  -- Volumetric stage beams on fixtures
local INDIVIDUAL_RAYCAST           = false -- true = per-fixture beam raycast occlusion (heavier)
local ENABLE_REDUCER               = true  -- true = batch pixel SpotLight groups via Reducer (toggleable in About)

local WALLPAPER_ASSET              = ""    -- Optional rbxassetid:// background for console
local WALLPAPER_TRANSPARENCY       = 0.65
local START_DOCKED                 = false

local DEFAULT_LOCALE: LocaleCode   = "en"

return {
	Version = "1.0.0",
	whitelist = {
		methods  = AUTH_METHODS,
		security = KICK_ON_TAMPER,
		details  = {
			users    = ALLOWED_USERS,
			roles    = HARDCODED_ROLES,
			gamepass = GAMEPASS_ID,
			asset    = ASSET_ID,
			group    = {
				id   = GROUP_ID,
				rank = GROUP_MIN_RANK,
			},
		},
	},

	showfile = {
		name     = SHOW_NAME,
		autosave = SHOW_AUTOSAVE,
		users    = SHOW_EDITORS,
	},

	fixtures = {
		beams = ENABLE_BEAMS,
		individualRaycast = INDIVIDUAL_RAYCAST,
		reducer = ENABLE_REDUCER,
	},

	canvas = {
		wallpaper             = WALLPAPER_ASSET,
		wallpaperTransparency = WALLPAPER_TRANSPARENCY,
		startDocked           = START_DOCKED,
	},

	locale = {
		default = DEFAULT_LOCALE,
	},
}
