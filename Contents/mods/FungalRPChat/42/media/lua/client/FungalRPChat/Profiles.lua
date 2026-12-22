-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Chat names and name colours of other players, as the server last sent them. Every relayed message also carries
-- the speaker's name and colour, so this mostly matters for vanilla messages, typing indicators, and menus.

require "FungalRPChat/Core"
require "FungalRPChat/Text"

local FRPC = FungalRPChat
local Text = FRPC.Text

local Profiles = {}
FRPC.Profiles = Profiles

-- username -> { n = name, c = colour or nil, custom = bool, v = voice prefix or nil }
Profiles.byUser = {}

function Profiles.reset()
    Profiles.byUser = {}
end

function Profiles.set(p)
    if type(p) ~= "table" or type(p.u) ~= "string" then return end
    local old = Profiles.byUser[p.u]
    Profiles.byUser[p.u] = { n = p.n, c = Text.toColor(p.c), custom = p.custom and true or false,
        v = (type(p.v) == "string" and p.v) or (old and old.v) }
    local me = getPlayer()
    if me and me:getUsername() == p.u and FRPC.Options then
        FRPC.Options.nameColor = Text.toColor(p.c)
    end
end

local function characterName(player)
    local d = player and player:getDescriptor()
    if d == nil then return nil end
    local n = Text.trim(tostring(d:getForename() or "") .. " " .. tostring(d:getSurname() or ""))
    if n == "" then return nil end
    return n
end

-- Chat name for a username (or nil username). Falls back to the character's name, then the username.
function Profiles.name(username)
    local p = username and Profiles.byUser[username]
    if p and p.n then return p.n end
    local player = username and getPlayerFromUsername(username)
    return characterName(player) or username or "?"
end

-- Name colour for a username, readable on the chat background.
function Profiles.color(username, override)
    local c = Text.toColor(override)
    if c == nil then
        local p = username and Profiles.byUser[username]
        c = p and p.c
    end
    return Text.readable(c or Text.defaultNameColor(username))
end

-- Voice prefix (VoiceFemale, VoiceMale...) of a player, or nil if the server hasn't sent it.
function Profiles.voice(username)
    local p = username and Profiles.byUser[username]
    return p and p.v
end

function Profiles.isCustom(username)
    local p = username and Profiles.byUser[username]
    return p ~= nil and p.custom
end

return Profiles
