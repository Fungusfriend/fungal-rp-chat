-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Focus Mode and the Focal Speaker. Both only filter what this client shows: the chat log keeps every message, so
-- hidden ones come back when the filter is turned off (ChatLog.visibility / ChatLog.focusFiltered).
--   Focus Mode: other players' RP messages from further than the Focus range (Options > Mods) are hidden, or shown
--               smaller and darker (Focus style "Dim"). Shouts (/yell, /yme) always come through.
--   Focal Speaker: right-click a player > "Listen to <name>": only their RP messages are shown (and shouts).

require "FungalRPChat/Core"
require "FungalRPChat/ChatLog"
require "FungalRPChat/Profiles"

local FRPC = FungalRPChat
local ChatLog = FRPC.ChatLog

local Focus = {}
FRPC.Focus = Focus

Focus.on = false
Focus.focal = nil -- username

-- The chat's title-bar button picks up the new state in its next prerender (ISChat:makeFade).
local function changed()
    ChatLog.renderAll()
end

function Focus.toggle()
    Focus.on = not Focus.on
    ChatLog.addSystem(getText(Focus.on and "IGUI_FRPC_FocusOn" or "IGUI_FRPC_FocusOff",
        tostring(FRPC.Options.focusRange:getValue())))
    changed()
end

function Focus.setFocal(username)
    if username == Focus.focal then return end
    Focus.focal = username
    if username then
        ChatLog.addSystem(getText("IGUI_FRPC_ListenOn", FRPC.Profiles.name(username)))
    else
        ChatLog.addSystem(getText("IGUI_FRPC_ListenOff"))
    end
    changed()
end

-- Context menu: "Listen to <name>" on players near the clicked squares ----------------------------------------------

local function isOtherPlayer(o, me)
    return o ~= nil and o ~= me and instanceof(o, "IsoPlayer") and not o:isAnimal()
        and (not o:isInvisible() or (me:getRole() and me:getRole():hasCapability(Capability.SeesInvisiblePlayers)))
end

-- Players standing on or next to the clicked squares, nearest-first not needed: the menu lists each once.
function Focus.playersNear(worldobjects, me)
    local found, seen = {}, {}
    local squares = {}
    for _, o in ipairs(worldobjects or {}) do
        local sq = o.getSquare and o:getSquare() or nil
        if sq then squares[#squares + 1] = sq end
    end
    local cell = getCell()
    for _, sq in ipairs(squares) do
        for dx = -1, 1 do
            for dy = -1, 1 do
                local s = cell:getGridSquare(sq:getX() + dx, sq:getY() + dy, sq:getZ())
                local movers = s and s:getMovingObjects()
                if movers then
                    for i = 0, movers:size() - 1 do
                        local m = movers:get(i)
                        if isOtherPlayer(m, me) and not seen[m:getUsername()] then
                            seen[m:getUsername()] = true
                            found[#found + 1] = m
                        end
                    end
                end
            end
        end
    end
    return found
end

local function onFillWorldObjectContextMenu(playerNum, context, worldobjects, test)
    if test or not isClient() then return end
    local me = getSpecificPlayer(playerNum)
    if me == nil then return end
    local ok, players = pcall(Focus.playersNear, worldobjects, me)
    if not ok then
        FRPC.log("playersNear: %s", tostring(players))
        return
    end
    for _, p in ipairs(players) do
        local u = p:getUsername()
        if Focus.focal == u then
            context:addOption(getText("ContextMenu_FRPC_StopListening", FRPC.Profiles.name(u)), nil,
                function() Focus.setFocal(nil) end)
        else
            context:addOption(getText("ContextMenu_FRPC_Listen", FRPC.Profiles.name(u)), nil,
                function() Focus.setFocal(u) end)
        end
    end
    if Focus.focal ~= nil and #players == 0 then
        context:addOption(getText("ContextMenu_FRPC_StopListening", FRPC.Profiles.name(Focus.focal)), nil,
            function() Focus.setFocal(nil) end)
    end
end

local function onGameStart()
    Focus.on = false
    Focus.focal = nil
end

Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
Events.OnGameStart.Add(onGameStart)

return Focus
