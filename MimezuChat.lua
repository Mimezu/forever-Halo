-- MimezuChat: where your next talk goes (Say, Party, Guild...) and how (Voice or Normal words),
-- shared by Gamepad Companion, Halo and RP Voice. The same file ships in each; the newest copy
-- loaded wins, as a library would, so the list and the picks live in one place.
--
-- A pick is a secure macro, "/run MimezuChat.Pick("party")", on a pad key, a ring slice or a bar
-- slot. It only saves the choice (RP Voice keeps it, per character). Nothing here opens chat,
-- focuses it or changes its type: done from addon code, that taints the pad's chat bindings.
-- The talk itself (WoW Helper) types "/p " before the line, so the chat box switches as if you
-- had typed it.
local VERSION = 1
local lib = _G.MimezuChat
if type(lib) == "table" and (tonumber(lib.version) or 0) >= VERSION then return end
lib = type(lib) == "table" and lib or {}
_G.MimezuChat = lib
lib.version = VERSION

local I = "Interface\\Icons\\"
-- key, label, icon; chat: the chat type the line goes out as; slash: typed before it, or
-- channel: a numbered channel found by name; talk: a way of talking instead of a channel.
lib.PICKS = {
	{ key = "say", label = "Say", icon = I .. "INV_Misc_Note_04", chat = "SAY", slash = "/s" },
	{ key = "party", label = "Party", icon = I .. "INV_Misc_GroupNeedMore", chat = "PARTY", slash = "/p" },
	{ key = "raid", label = "Raid", icon = I .. "Spell_Holy_PrayerOfFortitude", chat = "RAID", slash = "/ra" },
	{ key = "guild", label = "Guild", icon = I .. "INV_Shirt_GuildTabard_01", chat = "GUILD", slash = "/g" },
	{ key = "general", label = "General", icon = I .. "INV_Misc_Map_02", chat = "CHANNEL", channel = "General" },
	{ key = "trade", label = "Trade", icon = I .. "INV_Misc_Coin_01", chat = "CHANNEL", channel = "Trade" },
	{ key = "yell", label = "Yell", icon = I .. "Ability_Warrior_BattleShout", chat = "YELL", slash = "/y" },
	{ key = "emote", label = "Emote", icon = I .. "Spell_Holy_Heal", chat = "EMOTE", slash = "/e" },
	{ key = "reply", label = "Reply", icon = I .. "INV_Letter_15", chat = "WHISPER", slash = "/r" },
	{ key = "voice", label = "Voice", icon = I .. "Spell_Shadow_Charm", talk = "voice" },
	{ key = "normal", label = "Normal words", icon = I .. "INV_Misc_Note_01", talk = "normal" },
}
local BY_KEY = {}
for _, p in ipairs(lib.PICKS) do BY_KEY[p.key] = p end

function lib.Get(key) return BY_KEY[key] end
function lib.IsChannel(key) local p = BY_KEY[key]; return p ~= nil and p.chat ~= nil end

-- The secure macro a host puts on its button
function lib.Macro(key)
	if not BY_KEY[key] then return nil end
	return '/run MimezuChat.Pick("' .. key .. '")'
end

-- The keeper of the picks (RP Voice): { get = fn() -> to, talk; set = fn(pick) }.
function lib.SetKeeper(keeper) lib.keeper = keeper end

-- Where talks go and how, as kept: channel key (or nil: the chat box's own) and "voice"|"normal"
function lib.Current()
	if lib.keeper and lib.keeper.get then return lib.keeper.get() end
	return nil, nil
end

-- True when this pick is the one in use (a ring slice lit)
function lib.IsOn(key)
	local p = BY_KEY[key]
	if not p then return false end
	local to, talk = lib.Current()
	if p.talk then return talk == p.talk end
	return to == key
end

local function Say(msg)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then
		UIErrorsFrame:AddMessage(msg, 1, 0.82, 0)
	elseif DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	end
end

function lib.Pick(key)
	local p = BY_KEY[key]
	if not p then return end
	if not (lib.keeper and lib.keeper.set) then return Say("Needs RP Voice") end
	lib.keeper.set(p)
	Say("Talk: " .. p.label)
end

-- The numbered channel whose name starts with name ("Trade" -> 2), or nil
function lib.ChannelNumber(name, getChannelName)
	getChannelName = getChannelName or _G.GetChannelName
	if type(getChannelName) ~= "function" then return nil end
	for i = 1, 20 do
		local ok, id, chName = pcall(getChannelName, i)
		if ok and tonumber(id) and id > 0 and type(chName) == "string" and chName:sub(1, #name) == name then
			return id
		end
	end
	return nil
end

-- What is typed before a talk's line for this channel ("/p", "/2"), or nil (not in that channel)
function lib.Slash(key, getChannelName)
	local p = BY_KEY[key]
	if not (p and p.chat) then return nil end
	if p.slash then return p.slash end
	local n = lib.ChannelNumber(p.channel, getChannelName)
	return n and ("/" .. n) or nil
end

return lib
