-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Typing indicators.
--   Sending: while the chat box has focus and holds a message, the channel it would go to is sent to the server on
--            change and every few seconds (keepalive); losing focus or emptying the box sends "stopped".
--   Showing: the server tells each nearby player which kind to draw (Rules.typingKind):
--              on      animated dots     typing in a channel you can hear from here
--              far     small grey dots   typing in a channel you can't hear from here (/w from 5 tiles)
--              hidden  violet [...]      typing in a channel you can't read (/admin, another faction)
-- Options > Mods > Typing indicators turns both off.

require "Chat/ISChat"
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Options"
require "FungalRPChat/Net"
require "FungalRPChat/ChatLog"

local FRPC = FungalRPChat
local Text = FRPC.Text
local Options = FRPC.Options

local Typing = {}
FRPC.Typing = Typing

Typing.EXPIRE_MS = 8000     -- an indicator without a keepalive disappears after this
Typing.KEEPALIVE_MS = 4000
Typing.MIN_SEND_MS = 250    -- server drops starts closer than 150 ms
Typing.HEAD_Z = 0.78        -- head height in floor levels

-- username -> { k = kind, t = ms }
Typing.remote = {}

function Typing.set(username, kind)
    if kind == nil then
        Typing.remote[username] = nil
    else
        Typing.remote[username] = { k = kind, t = getTimestampMs() }
    end
end

function Typing.clear(username)
    Typing.remote[username] = nil
end

-- Sending --------------------------------------------------------------------------------------------------------

local sentStream, sentAt = nil, 0

-- The channel the current chat input goes to, or nil if not typing a message.
function Typing.currentStream()
    local chat = ISChat.instance
    if not ISChat.focused or chat == nil or chat.textEntry == nil or chat.chatText == nil then return nil end
    local text = chat.textEntry:getInternalText() or ""
    local stream, body = Text.streamFor(text, FRPC.ChatLog.tabKey(chat.chatText.tabID))
    if stream == nil or Text.trim(body or "") == "" then return nil end
    return stream.id
end

local function onTick()
    if not isClient() then return end
    local want = nil
    if Options.typing:getValue() then want = Typing.currentStream() end
    local now = getTimestampMs()
    local due = want ~= sentStream or (want ~= nil and now - sentAt >= Typing.KEEPALIVE_MS)
    if not due or now - sentAt < Typing.MIN_SEND_MS then return end
    if FRPC.Net.sendTyping(want) then
        sentStream, sentAt = want, now
    end
end

-- Drawing --------------------------------------------------------------------------------------------------------

local STYLE = {
    on = { r = 1.00, g = 1.00, b = 1.00, a = 0.95, font = UIFont.Medium },
    far = { r = 0.70, g = 0.70, b = 0.70, a = 0.75, font = UIFont.Small },
    hidden = { r = 0.78, g = 0.62, b = 1.00, a = 0.90, font = UIFont.Small },
}

local function label(kind, now)
    if kind == "hidden" then return "[...]" end
    if kind == "far" then return "..." end
    local n = math.floor(now / 400) % 3 + 1
    return string.rep(".", n) .. string.rep(" ", 3 - n)
end

local function onPreUIDraw()
    if next(Typing.remote) == nil then return end
    local now = getTimestampMs()
    local show = Options.typing:getValue()
    local me = getPlayer()
    local tm = getTextManager()
    local playerNum = me and me:getPlayerNum() or 0
    for username, st in pairs(Typing.remote) do
        local p = show and me and getPlayerFromUsername(username) or nil
        if now - st.t > Typing.EXPIRE_MS then
            Typing.remote[username] = nil
        elseif p ~= nil and p ~= me then
            local sq = p:getCurrentSquare()
            if sq ~= nil and sq:isCanSee(playerNum) then
                local x, y, z = p:getX(), p:getY(), p:getZ() + Typing.HEAD_Z
                local sx, sy = isoToScreenX(playerNum, x, y, z), isoToScreenY(playerNum, x, y, z)
                local style = STYLE[st.k] or STYLE.on
                local text = label(st.k, now)
                local h = tm:getFontHeight(style.font)
                tm:DrawStringCentre(style.font, sx + 1, sy - h + 1, text, 0, 0, 0, style.a * 0.6)
                tm:DrawStringCentre(style.font, sx, sy - h, text, style.r, style.g, style.b, style.a)
            end
        end
    end
end

local function onGameStart()
    Typing.remote = {}
    sentStream, sentAt = nil, 0
end

Events.OnTick.Add(onTick)
Events.OnPreUIDraw.Add(onPreUIDraw)
Events.OnGameStart.Add(onGameStart)

return Typing
