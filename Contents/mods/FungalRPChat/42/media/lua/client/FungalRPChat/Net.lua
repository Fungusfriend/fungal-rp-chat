-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Client side of the server relay: sends chat, typing state, names, and colours, and hands what the server sends to
-- the chat log, bubbles, typing indicators, and notifications. Command list: see server/FungalRPChat/Server.lua.

require "FungalRPChat/Core"
require "FungalRPChat/Profiles"

local FRPC = FungalRPChat

local Net = {}
FRPC.Net = Net

local function send(command, args)
    local player = getPlayer()
    if player == nil or not isClient() then return false end
    sendClientCommand(player, FRPC.MODULE, command, args or {})
    return true
end

function Net.sendMessage(streamId, text, origin)
    return send("msg", { s = streamId, t = text, o = origin })
end

function Net.sendTyping(streamId)
    return send("typing", { s = streamId })
end

function Net.setName(name)
    return send("setName", { n = name or "" })
end

function Net.setColor(c)
    if c == nil then return send("setColor", { reset = true }) end
    return send("setColor", { r = c.r, g = c.g, b = c.b })
end

-- Receiving --------------------------------------------------------------------------------------------------------

local handlers = {}

function handlers.msg(args)
    if type(args.u) ~= "string" or type(args.t) ~= "string" or FRPC.STREAM_BY_ID[args.s] == nil then return end
    FRPC.Profiles.set({ u = args.u, n = args.n, c = args.c, custom = FRPC.Profiles.isCustom(args.u) })
    if FRPC.Typing then FRPC.Typing.clear(args.u) end
    local entry, visibility = FRPC.ChatLog.addRelayed(args)
    if entry == nil then return end -- muted
    if FRPC.Bubbles then FRPC.Bubbles.showRelayed(entry, visibility) end
    if visibility ~= "hide" and FRPC.Notify then FRPC.Notify.onRelayed(entry) end
end

function handlers.ph(args)
    if type(args.u) ~= "string" or FRPC.STREAM_BY_ID[args.s] == nil then return end
    if FRPC.Bubbles then FRPC.Bubbles.showPlaceholder(args.u, args.s) end
end

function handlers.typ(args)
    if type(args.u) ~= "string" then return end
    if FRPC.Typing then FRPC.Typing.set(args.u, args.k) end
end

function handlers.profile(args)
    FRPC.Profiles.set(args)
end

function handlers.profiles(args)
    if type(args.list) ~= "table" then return end
    for _, p in pairs(args.list) do FRPC.Profiles.set(p) end
end

function handlers.notice(args)
    if type(args.key) ~= "string" then return end
    FRPC.ChatLog.addSystem(getText(args.key, args.arg))
end

local function onServerCommand(module, command, args)
    if module ~= FRPC.MODULE then return end
    local h = handlers[command]
    if h == nil then return end
    local ok, err = pcall(h, args or {})
    if not ok then FRPC.info("error handling %s: %s", tostring(command), tostring(err)) end
end

-- Say hello once the local player exists, so the server sends everyone's name and colour.
local helloSent = false
local function onTick()
    if helloSent then return end
    if getPlayer() == nil or not isClient() then return end
    helloSent = send("hello", {})
end

local function onGameStart()
    helloSent = false
    FRPC.Profiles.reset()
end

Events.OnServerCommand.Add(onServerCommand)
Events.OnTick.Add(onTick)
Events.OnGameStart.Add(onGameStart)

return Net
