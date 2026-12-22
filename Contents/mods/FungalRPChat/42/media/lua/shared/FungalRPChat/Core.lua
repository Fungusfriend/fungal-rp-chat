-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Shared namespace, chat streams, and sandbox lookups for Fungal RP Chat.
--
-- RP channels (say, low, whisper, yell, the /me family, and /looc) don't use vanilla chat: the client sends them to
-- the server with sendClientCommand, and the server relays them to the players in range (Server.lua). Vanilla
-- channels (faction, safehouse, /all, private messages, admin) still go through the game's own chat.

FungalRPChat = FungalRPChat or {}
local FRPC = FungalRPChat

FRPC.VERSION = "0.1.0"
FRPC.MODULE = "FungalRPChat"

-- kind:  speech (dialogue, auto-quoted), action (/me family), ooc (/looc), vanilla (sent through the game's chat).
-- range: key into FRPC.RANGE_DEFAULTS / the sandbox "<range>Range" option.
-- tab:   tab the stream belongs to; it's the default stream there when listed in FRPC.TAB_DEFAULT.
-- check: command passed to vanilla checkPlayerCanUseChat for vanilla streams.
FRPC.STREAMS = {
    { id = "say",       cmds = { "/say", "/s" },             kind = "speech", range = "Say",     tab = "main" },
    { id = "low",       cmds = { "/low", "/l" },             kind = "speech", range = "Low",     tab = "main" },
    { id = "whisper",   cmds = { "/whisper", "/w" },         kind = "speech", range = "Whisper", tab = "main" },
    { id = "yell",      cmds = { "/yell", "/y", "/shout" },  kind = "speech", range = "Yell",    tab = "main" },
    { id = "me",        cmds = { "/me", "/m" },              kind = "action", range = "Say",     tab = "main" },
    { id = "lme",       cmds = { "/lme", "/lm" },            kind = "action", range = "Low",     tab = "main" },
    { id = "wme",       cmds = { "/wme", "/wm" },            kind = "action", range = "Whisper", tab = "main" },
    { id = "yme",       cmds = { "/yme", "/ym" },            kind = "action", range = "Yell",    tab = "main" },
    { id = "looc",      cmds = { "/looc", "/lo" },           kind = "ooc",    range = "Looc",    tab = "ooc" },
    { id = "faction",   cmds = { "/faction", "/f" },         kind = "vanilla", tab = "main", check = "/f" },
    { id = "safehouse", cmds = { "/safehouse", "/sh" },      kind = "vanilla", tab = "main", check = "/sh" },
    { id = "general",   cmds = { "/all" },                   kind = "vanilla", tab = "main", check = "/all" },
    { id = "pm",        cmds = { "/pm" },                    kind = "vanilla", tab = "main", check = "/w" },
    { id = "admin",     cmds = { "/admin", "/a" },           kind = "vanilla", tab = "admin", check = "/admin" },
}

FRPC.STREAM_BY_ID = {}
for _, s in ipairs(FRPC.STREAMS) do FRPC.STREAM_BY_ID[s.id] = s end

FRPC.TAB_DEFAULT = { main = "say", ooc = "looc", admin = "admin" }

-- Chat commands handled by the mod itself (never sent as chat).
FRPC.MOD_COMMANDS = {
    ["/name"] = "name",
    ["/rphelp"] = "help",
    ["/focus"] = "focus",
}

-- Defaults when the sandbox option is missing (e.g. an old save before the option existed). Tiles.
FRPC.RANGE_DEFAULTS = { Say = 20, Low = 8, Whisper = 2, Yell = 60, Looc = 20, Visible = 45 }

function FRPC.sandbox(name, default)
    local sv = SandboxVars and SandboxVars.FungalRPChat
    if sv == nil then return default end
    local v = sv[name]
    if v == nil then return default end
    return v
end

function FRPC.getRange(rangeKey)
    return FRPC.sandbox(rangeKey .. "Range", FRPC.RANGE_DEFAULTS[rangeKey] or 20)
end

function FRPC.streamRange(stream)
    if type(stream) == "string" then stream = FRPC.STREAM_BY_ID[stream] end
    if stream == nil or stream.range == nil then return nil end
    return FRPC.getRange(stream.range)
end

-- Streams carried by the mod's own relay (everything but vanilla).
function FRPC.isRelayed(stream)
    if type(stream) == "string" then stream = FRPC.STREAM_BY_ID[stream] end
    return stream ~= nil and stream.kind ~= "vanilla"
end

function FRPC.isLoud(stream)
    if type(stream) == "string" then stream = FRPC.STREAM_BY_ID[stream] end
    return stream ~= nil and stream.range == "Yell"
end

-- Placeholder bubble shown to players who can see the speaker but are out of range. nil: no placeholder.
FRPC.PLACEHOLDER_KEYS = {
    say = "IGUI_FRPC_PlaceholderSay",
    low = "IGUI_FRPC_PlaceholderLow",
    whisper = "IGUI_FRPC_PlaceholderWhisper",
    yell = "IGUI_FRPC_PlaceholderYell",
}

-- Distance used for every range check: flat distance plus a penalty per floor of height difference, so talking
-- through a floor carries less far.
FRPC.FLOOR_PENALTY = 3

function FRPC.distance(x1, y1, z1, x2, y2, z2)
    local dx, dy = x1 - x2, y1 - y2
    return math.sqrt(dx * dx + dy * dy) + math.abs((z1 or 0) - (z2 or 0)) * FRPC.FLOOR_PENALTY
end

function FRPC.info(fmt, ...)
    print("[FungalRPChat] " .. string.format(fmt, ...))
end

-- Printed only in debug mode (-debug).
function FRPC.log(fmt, ...)
    if isDebugEnabled() then
        FRPC.info(fmt, ...)
    end
end

return FRPC
