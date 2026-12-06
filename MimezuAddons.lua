-- MimezuAddons: shortcuts to the main windows of Mimezu's Forever addons, shared by Gamepad
-- Companion and Halo (their "Addons" pick: a pad key, a touch zone or a ring slice). The same
-- file ships in each; the newest copy loaded wins, as a library would, so the list lives in one
-- place.
--
-- A shortcut runs the addon's own slash command, as if typed (/cj, /halo, /gpc...): each opens
-- (or closes) its main window. Name and icon come from the addon's .toc (Title, IconTexture or
-- IconAtlas). Only addons that are loaded are offered. A pick is a macro,
-- "/run MimezuAddons.Open("halo")".
local VERSION = 1
local lib = _G.MimezuAddons
if type(lib) == "table" and (tonumber(lib.version) or 0) >= VERSION then return end
lib = type(lib) == "table" and lib or {}
_G.MimezuAddons = lib
lib.version = VERSION

local I = "Interface\\Icons\\"
-- key; addon: its folder; slash: its SlashCmdList key; args: after the command (none: the main
-- window); label: instead of the .toc's Title; icon: a texture when the .toc has only an atlas
-- (a ring slice takes textures)
lib.LIST = {
	{ key = "journal", addon = "CompanionJournal", slash = "COMPANIONJOURNAL" },
	{ key = "myjournal", addon = "CompanionJournal", slash = "COMPANIONJOURNAL", args = "me", label = "My journal",
		icon = I .. "INV_Misc_Book_09" },
	{ key = "companion", addon = "GamepadCompanion", slash = "GAMEPADCOMPANION", icon = I .. "INV_Misc_Gear_01" },
	{ key = "halo", addon = "Halo", slash = "HALO" },
	{ key = "framegambit", addon = "FrameGambit", slash = "FRAMEGAMBIT" },
	{ key = "bindcards", addon = "BindCards", slash = "BINDCARDS" },
	{ key = "goblin", addon = "TenMinuteGoblin", slash = "TENMINUTEGOBLIN" },
	{ key = "gearglance", addon = "GearGlance", slash = "GEARGLANCE" },
	{ key = "windows", addon = "ForeverWindows", slash = "FOREVERWINDOWS" },
	{ key = "resonance", addon = "Resonance", slash = "RESONANCEFOREVER" },
	{ key = "petal", addon = "PETAL", slash = "PETAL" },
	{ key = "rpvoice", addon = "RPVoice", slash = "RPVOICE" },
	{ key = "voicebind", addon = "VoicePad", slash = "VOICEPAD", icon = I .. "Spell_Holy_Silence" },
	{ key = "mementos", addon = "MapMementos", slash = "MAPMEMENTOS" },
	{ key = "looks", addon = "WardrobeTimeCapsule", slash = "WARDROBETIMECAPSULE" },
	{ key = "graphicslab", addon = "GraphicsLab", slash = "GRAPHICSLAB" },
	{ key = "horizon", addon = "Horizon", slash = "HORIZON" },
	{ key = "heirloom", addon = "Heirloom", slash = "HEIRLOOM" },
}
local BY_KEY = {}
for _, e in ipairs(lib.LIST) do BY_KEY[e.key] = e end
lib.QUESTION = I .. "INV_Misc_QuestionMark"

local function Meta(addon, field)
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
	if type(get) ~= "function" then return nil end
	local ok, value = pcall(get, addon, field)
	return ok and type(value) == "string" and value ~= "" and value or nil
end

function lib.Get(key) return BY_KEY[key] end

-- The name: the entry's own, else the .toc's Title without its colours
function lib.Label(e)
	if not e then return "Addon" end
	if e.label then return e.label end
	local title = Meta(e.addon, "Title")
	title = title and title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return title or e.addon
end

-- The .toc's atlas, or nil
function lib.Atlas(e) return e and not e.icon and Meta(e.addon, "IconAtlas") or nil end
-- A texture: the entry's own, else the .toc's IconTexture
function lib.Icon(e)
	return e and (e.icon or Meta(e.addon, "IconTexture")) or lib.QUESTION
end

function lib.Loaded(e)
	if not e then return false end
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
	if type(loaded) ~= "function" then return false end
	local ok, yes = pcall(loaded, e.addon)
	return ok and yes and true or false
end

-- The entries whose addon is loaded, in list order
function lib.Available()
	local list = {}
	for _, e in ipairs(lib.LIST) do if lib.Loaded(e) then list[#list + 1] = e end end
	return list
end

function lib.Macro(key) return '/run MimezuAddons.Open("' .. key .. '")' end

-- Run the addon's command, as typed; false when it is not there
function lib.Open(key)
	local e = BY_KEY[key]
	local run = e and _G.SlashCmdList and _G.SlashCmdList[e.slash]
	if type(run) ~= "function" then return false end
	run(e.args or "")
	return true
end
