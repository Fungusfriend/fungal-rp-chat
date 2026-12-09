-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Hovering a chat message outlines the player who sent it, the way hovering an item in the inventory outlines it in
-- the world, and draws a faint band behind the message.
--
-- A character's outline is cleared every frame unless set again (IsoMovingObject.renderlast), so it's re-applied
-- every tick while the mouse stays on the message.

require "Chat/ISChat"
require "FungalRPChat/Core"
require "FungalRPChat/ChatLog"

local FRPC = FungalRPChat
local ChatLog = FRPC.ChatLog

local Hover = {}
FRPC.Hover = Hover

Hover.BAND = { r = 1, g = 1, b = 1, a = 0.08 }

-- { tab, y1, y2, target = IsoPlayer or nil, playerNum }
Hover.current = nil

local function outline(playerNum, target, on)
    target:setHighlighted(playerNum, on, false)
    target:setOutlineHighlight(playerNum, on)
    if on then
        local color = getCore():getWorldItemHighlightColor()
        target:setHighlightColor(playerNum, color)
        target:setOutlineHighlightCol(playerNum, color)
    end
end

local function clear()
    local cur = Hover.current
    Hover.current = nil
    if cur and cur.target then pcall(outline, cur.playerNum, cur.target, false) end
end

-- The message under the mouse in the chat's active tab: entry, y1, y2, tab.
local function hovered()
    local chat = ISChat.instance
    if chat == nil or not chat:getIsVisible() then return nil end
    local tab = chat.chatText
    if tab == nil or not tab:isMouseOver() then return nil end
    local e, y1, y2 = ChatLog.entryAt(tab, tab:getMouseY())
    if e == nil then return nil end
    return e, y1, y2, tab
end

local function onTick()
    local me = getPlayer()
    if me == nil then
        clear()
        return
    end
    local e, y1, y2, tab = hovered()
    if e == nil or e.u == nil then
        clear()
        return
    end
    local target = getPlayerFromUsername(e.u)
    if target == me then target = nil end
    local cur = Hover.current
    if cur and cur.target and cur.target ~= target then clear() end
    local playerNum = me:getPlayerNum()
    Hover.current = { tab = tab, y1 = y1, y2 = y2, target = target, playerNum = playerNum }
    if target then outline(playerNum, target, true) end
end

-- Called from the chat tab's render (ChatLog.hookTab), under the text.
function Hover.drawBand(tab)
    local cur = Hover.current
    if cur == nil or cur.tab ~= tab then return end
    local c = Hover.BAND
    tab:drawRect(0, tab.marginTop + cur.y1, tab:getWidth(), cur.y2 - cur.y1, c.a, c.r, c.g, c.b)
end

Events.OnTick.Add(function()
    local ok, err = pcall(onTick)
    if not ok then
        Hover.current = nil
        FRPC.log("hover: %s", tostring(err))
    end
end)

return Hover
