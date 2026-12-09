-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Server side of Fungal RP Chat: relays RP messages and typing indicators to the players in range, stores chat names
-- and name colours, and applies the action bonus.
--
-- Client -> server commands (module FRPC.MODULE):
--   hello    {}                                 joined: send me everyone's profile, tell everyone mine
--   msg      { s = stream, t = text, o = origin }  origin "faction"/"safehouse": local copy of that channel
--   typing   { s = stream } or {}               started (or changed channel) / stopped typing
--   setName  { n = name }                       "" resets to the character name
--   setColor { r, g, b } or { reset = true }
-- Server -> client commands:
--   msg      { id, s, u, n, c, t, x, y, z, o }  full message
--   ph       { s, u, x, y, z }                  placeholder: speaker in sight but out of range
--   typ      { u, k }                           k = "on" / "hidden" / "far", nil = stopped
--   profile  { u, n, c, custom, v }              v = voice prefix (VoiceFemale...), for notification cues
--   profiles { list = { profile, ... } }
--   notice   { key, arg }                       a line for the player's chat, from a translation key

if not isServer() then return end

require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Rules"

local FRPC = FungalRPChat
local Text = FRPC.Text
local Rules = FRPC.Rules

local Server = {}
FRPC.Server = Server

local MODDATA_KEY = "FungalRPChat"

-- username -> { lastMsg = ms, lastTyping = ms, lastBonus = ms, typing = streamId }
local state = {}
local nextId = 0

local function stateOf(username)
    local s = state[username]
    if s == nil then
        s = {}
        state[username] = s
    end
    return s
end

local function store()
    local md = ModData.getOrCreate(MODDATA_KEY)
    if md.players == nil then md.players = {} end
    return md.players
end

local function send(player, command, args)
    sendServerCommand(player, FRPC.MODULE, command, args)
end

local function notice(player, key, arg)
    send(player, "notice", { key = key, arg = arg })
end

local function onlinePlayers()
    local list = getOnlinePlayers()
    local out = {}
    if list == nil then return out end
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        if p ~= nil and not p:isDead() then out[#out + 1] = p end
    end
    return out
end

local function hasCap(player, capName)
    local role = player:getRole()
    local cap = Capability and Capability[capName]
    return role ~= nil and cap ~= nil and role:hasCapability(cap)
end

-- Profiles ---------------------------------------------------------------------------------------------------------

local function charKeyOf(player)
    local d = player:getDescriptor()
    if d == nil then return "" end
    return tostring(d:getForename() or "") .. "|" .. tostring(d:getSurname() or "")
end

local function characterName(player)
    local d = player:getDescriptor()
    local n = ""
    if d ~= nil then
        n = Text.trim(tostring(d:getForename() or "") .. " " .. tostring(d:getSurname() or ""))
    end
    if n == "" then n = player:getUsername() end
    return n
end

local function voicePrefixOf(player)
    local d = player:getDescriptor()
    local ok, v = pcall(function() return d and d:getVoicePrefix() end)
    if ok and type(v) == "string" then return v end
    return nil
end

function Server.profileOf(player)
    local u = player:getUsername()
    local e = store()[u]
    local name, custom = nil, false
    if e ~= nil and e.name ~= nil then
        if FRPC.sandbox("AllowCustomNames", true)
                and Rules.nameStillValid(e, charKeyOf(player), player:getHoursSurvived()) then
            name, custom = e.name, true
        elseif not Rules.nameStillValid(e, charKeyOf(player), player:getHoursSurvived()) then
            -- A new character: the old character's name doesn't carry over.
            e.name, e.charKey, e.hours = nil, nil, nil
        end
    end
    return {
        u = u,
        n = name or characterName(player),
        c = e and Text.toColor(e.color) or nil,
        custom = custom,
        v = voicePrefixOf(player),
    }
end

local function broadcastProfile(player)
    local p = Server.profileOf(player)
    for _, other in ipairs(onlinePlayers()) do
        send(other, "profile", p)
    end
end

-- Membership of vanilla channels -----------------------------------------------------------------------------------

local function sameFaction(speakerName, otherName)
    local f = Faction.getPlayerFaction(speakerName)
    return f ~= nil and (f:isOwner(otherName) or f:isMember(otherName))
end

local function sameSafehouse(speakerName, otherName)
    local sh = SafeHouse.hasSafehouse(speakerName)
    return sh ~= nil and sh:playerAllowed(otherName)
end

-- Whether `viewer` can read `stream` (a vanilla stream) when `speaker` uses it.
local function canRead(stream, speaker, viewer)
    local s, v = speaker:getUsername(), viewer:getUsername()
    if stream.id == "general" then return true end
    if stream.id == "faction" then return sameFaction(s, v) end
    if stream.id == "safehouse" then return sameSafehouse(s, v) end
    if stream.id == "admin" then return hasCap(viewer, "AdminChat") end
    return false -- private messages: the recipient isn't known until it's sent
end

-- Messages --------------------------------------------------------------------------------------------------------

local function round1(x)
    return math.floor(x * 10 + 0.5) / 10
end

local function hearing(player)
    return {
        deaf = player:hasTrait(CharacterTrait.DEAF),
        hardOfHearing = player:hasTrait(CharacterTrait.HARD_OF_HEARING),
    }
end

local function applyBonus(player)
    local stats = player:getStats()
    local mask = 0
    local seen = {}
    for _, d in ipairs(Rules.bonusDeltas()) do
        local stat = CharacterStat[d.stat]
        if stat ~= nil then
            if d.delta < 0 then stats:remove(stat, -d.delta) else stats:add(stat, d.delta) end
            local bit = SyncPlayerStatsPacket.getBitMaskForStat(stat)
            if not seen[bit] then
                seen[bit] = true
                mask = mask + bit -- distinct powers of two, so + is a bitwise or
            end
        end
    end
    if mask ~= 0 then syncPlayerStats(player, mask) end
end

local function slowModeMs(player)
    if hasCap(player, "IgnoreChatSlowMode") then return 0 end
    local s = getServerOptions():getInteger("ChatMessageSlowModeTime") or 0
    return s * 1000
end

local MIN_MESSAGE_GAP_MS = 250 -- flood guard on top of the server's slow mode

local function onMessage(player, args)
    local stream = FRPC.STREAM_BY_ID[args.s]
    if stream == nil or not FRPC.isRelayed(stream) then return end
    local origin = nil
    if args.o == "faction" or args.o == "safehouse" then
        if stream.id ~= "low" then return end
        if not FRPC.sandbox(args.o == "faction" and "FactionLocalCopy" or "SafehouseLocalCopy", true) then return end
        origin = args.o
    end

    local limit = getServerOptions():getInteger("ChatMessageCharacterLimit") or 200
    local text = Text.sanitizeMessage(args.t, limit)
    if text == "" then return end

    local u = player:getUsername()
    local st = stateOf(u)
    local now = getTimestampMs()
    -- A faction/safehouse local copy goes out together with the vanilla message, so it skips the slow mode.
    local gap = origin and MIN_MESSAGE_GAP_MS or math.max(MIN_MESSAGE_GAP_MS, slowModeMs(player) - 500)
    if st.lastMsg ~= nil and now - st.lastMsg < gap then
        FRPC.log("dropped %s message from %s: too soon", stream.id, u)
        return
    end
    st.lastMsg = now
    st.typing = nil

    nextId = nextId + 1
    local profile = Server.profileOf(player)
    local sx, sy, sz = player:getX(), player:getY(), player:getZ()
    local full = {
        id = nextId, s = stream.id, u = u, n = profile.n, c = profile.c, t = text,
        x = round1(sx), y = round1(sy), z = round1(sz), o = origin,
    }
    local ph = { s = stream.id, u = u, x = full.x, y = full.y, z = full.z }
    local speakerHidden = player:isInvisible()

    local heard = 0
    for _, other in ipairs(onlinePlayers()) do
        local ou = other:getUsername()
        local skip = false
        if origin == "faction" and ou ~= u and sameFaction(u, ou) then skip = true end
        if origin == "safehouse" and ou ~= u and sameSafehouse(u, ou) then skip = true end
        if not skip then
            local who = hearing(other)
            who.speaker = (other == player)
            local d = FRPC.distance(sx, sy, sz, other:getX(), other:getY(), other:getZ())
            local kind = Rules.classify(stream, d, who)
            if kind == "full" then
                send(other, "msg", full)
                if not who.speaker then heard = heard + 1 end
            elseif kind == "placeholder" and not speakerHidden then
                send(other, "ph", ph)
            end
        end
    end

    writeLog("FungalRPChat", string.format("[%s] %s (%s) at %s,%s,%s%s: %s", stream.id, u, profile.n,
        tostring(math.floor(sx)), tostring(math.floor(sy)), tostring(math.floor(sz)),
        origin and (" via " .. origin) or "", text))

    if FRPC.isLoud(stream) then
        local radius = FRPC.sandbox("YellZombieRadius", 30)
        if radius > 0 then
            addSound(player, math.floor(sx), math.floor(sy), math.floor(sz), radius, radius)
        end
    end

    if Rules.bonusEligible(stream.id, text, st.lastBonus, now) then
        st.lastBonus = now
        applyBonus(player)
        FRPC.log("action bonus for %s (%s listeners)", u, tostring(heard))
    end
end

-- Typing -----------------------------------------------------------------------------------------------------------

local MIN_TYPING_GAP_MS = 150

local function onTyping(player, args)
    if not FRPC.sandbox("TypingIndicators", true) then return end
    local u = player:getUsername()
    local st = stateOf(u)
    local stream = args.s and FRPC.STREAM_BY_ID[args.s] or nil
    -- Rate-limit starts and channel changes only: a dropped stop would leave the indicator up until it expires.
    local now = getTimestampMs()
    if stream ~= nil and st.lastTyping ~= nil and now - st.lastTyping < MIN_TYPING_GAP_MS then return end
    if stream == nil and st.typing == nil then return end
    st.lastTyping = now

    st.typing = stream and stream.id or nil
    local sx, sy, sz = player:getX(), player:getY(), player:getZ()
    local invisible = player:isInvisible()
    for _, other in ipairs(onlinePlayers()) do
        if other ~= player and (not invisible or hasCap(other, "SeesInvisiblePlayers")) then
            local d = FRPC.distance(sx, sy, sz, other:getX(), other:getY(), other:getZ())
            if d <= FRPC.getRange("Visible") then
                local k = nil
                if stream ~= nil then
                    k = Rules.typingKind(stream, d, stream.kind == "vanilla" and canRead(stream, player, other))
                end
                send(other, "typ", { u = u, k = k })
            end
        end
    end
end

-- Names and colours ------------------------------------------------------------------------------------------------

local function onSetName(player, args)
    if not FRPC.sandbox("AllowCustomNames", true) then
        notice(player, "IGUI_FRPC_NamesDisabled")
        return
    end
    local u = player:getUsername()
    local players = store()
    local e = players[u] or {}
    local name = Text.sanitizeName(args.n, FRPC.sandbox("MaxNameLength", 32))
    if name == "" then
        e.name, e.charKey, e.hours = nil, nil, nil
        players[u] = e
        broadcastProfile(player)
        notice(player, "IGUI_FRPC_NameReset", Server.profileOf(player).n)
        return
    end
    e.name = name
    e.charKey = charKeyOf(player)
    e.hours = player:getHoursSurvived()
    players[u] = e
    writeLog("FungalRPChat", string.format("[name] %s is now %s", u, name))
    broadcastProfile(player)
    notice(player, "IGUI_FRPC_NameSet", name)
end

local function onSetColor(player, args)
    local u = player:getUsername()
    local players = store()
    local e = players[u] or {}
    if args.reset then
        e.color = nil
    else
        local c = Text.toColor(args)
        if c == nil then return end
        e.color = c
    end
    players[u] = e
    broadcastProfile(player)
end

local function onHello(player)
    local list = {}
    for _, other in ipairs(onlinePlayers()) do
        list[#list + 1] = Server.profileOf(other)
        local st = state[other:getUsername()]
        if other ~= player and st and st.typing then
            -- Someone was already typing: show their indicator to the newcomer.
            local stream = FRPC.STREAM_BY_ID[st.typing]
            local d = FRPC.distance(player:getX(), player:getY(), player:getZ(), other:getX(), other:getY(), other:getZ())
            if stream then
                local k = Rules.typingKind(stream, d, stream.kind == "vanilla" and canRead(stream, other, player))
                if k then send(player, "typ", { u = other:getUsername(), k = k }) end
            end
        end
    end
    send(player, "profiles", { list = list })
    broadcastProfile(player)
end

local handlers = {
    hello = onHello,
    msg = onMessage,
    typing = onTyping,
    setName = onSetName,
    setColor = onSetColor,
}

local function onClientCommand(module, command, player, args)
    if module ~= FRPC.MODULE then return end
    local h = handlers[command]
    if h == nil or player == nil then return end
    local ok, err = pcall(h, player, args or {})
    if not ok then FRPC.info("error in %s from %s: %s", command, tostring(player:getUsername()), tostring(err)) end
end

local function onCharacterDeath(character)
    if not instanceof(character, "IsoPlayer") then return end
    local u = character:getUsername()
    local e = u and store()[u]
    if e ~= nil and e.name ~= nil then
        e.name, e.charKey, e.hours = nil, nil, nil
    end
    if u then state[u] = nil end
end

Events.OnClientCommand.Add(onClientCommand)
Events.OnCharacterDeath.Add(onCharacterDeath)

return Server
