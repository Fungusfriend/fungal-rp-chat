-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Overhead bubbles, all drawn through ChatBubbleFix.Bubbles (on the player object the client has now, so they don't
-- hit vanilla's stale-player bug), in the speaker's name colour.
--   Relayed messages: say/low/whisper/yell and the /me family. /looc has no bubble.
--   Placeholders: [Distant Conversation] etc. when the speaker is in sight but out of range, or filtered out by
--   Focus Mode / the Focal Speaker.
--   Vanilla say/shout (the Shout key, other mods): vanilla's bubble is cancelled in OnAddMessage and redrawn here.

require "ChatBubbleFix/Core"
require "ChatBubbleFix/Bubbles"
require "ChatBubbleFix/Text"
require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/Profiles"
require "FungalRPChat/ChatLog"

local FRPC = FungalRPChat
local Text = FRPC.Text
local CBF = ChatBubbleFix.Bubbles

local Bubbles = {}
FRPC.Bubbles = Bubbles

Bubbles.PLACEHOLDER_COLOR = { r = 0.72, g = 0.72, b = 0.72 }

local function isMuted(username)
    local chat = ISChat.instance
    return chat ~= nil and chat.mutedUsers ~= nil and chat.mutedUsers[username] ~= nil
end

function Bubbles.showPlaceholder(username, streamId)
    local key = FRPC.PLACEHOLDER_KEYS[streamId]
    if key == nil or isMuted(username) then return end
    local c = Bubbles.PLACEHOLDER_COLOR
    CBF.show(username, getText(key), {
        raw = true, format = "shout", range = FRPC.getRange("Visible") + 5, r = c.r, g = c.g, b = c.b,
    })
end

function Bubbles.showRelayed(e, visibility)
    local stream = FRPC.STREAM_BY_ID[e.s]
    if stream == nil or stream.kind == "ooc" then return end
    if FRPC.ChatLog.focusFiltered(e) then
        -- Focus caps everyone else's range: show what a listener out of range would see.
        Bubbles.showPlaceholder(e.u, e.s)
        return
    end
    local c = FRPC.Profiles.color(e.u, e.c)
    local loud = FRPC.isLoud(stream)
    local line
    if stream.kind == "action" then
        line = "*" .. Text.escapeBubble(e.t) .. "*"
    elseif loud then
        line = Text.escapeBubble(e.t) -- shout bubbles don't read markup, like vanilla's
    else
        line = ChatBubbleFix.Text.parseForBubble(e.t) -- vanilla say markup: *red*, item icons
    end
    CBF.show(e.u, line, {
        raw = true, format = loud and "shout" or "say", range = (FRPC.streamRange(stream) or 20) + 2,
        r = c.r, g = c.g, b = c.b,
    })
end

-- Called from ISChat.addLineInChat (OnAddMessage), which runs before RangeBasedChat.showMessage draws the bubble.
-- Turning off overhead speech stops vanilla's bubble; this draws the same text in the name colour instead.
function Bubbles.redrawVanilla(message)
    if not message:isOverHeadSpeech() then return end
    local chatObj = message:getChat()
    if chatObj == nil then return end
    local kind = tostring(chatObj:getType())
    if kind ~= "say" and kind ~= "shout" then return end
    local author = message:getAuthor()
    if author == nil or author == "" then return end
    message:setOverHeadSpeech(false)
    local c = FRPC.Profiles.color(author)
    CBF.show(author, message:getText(), { format = kind, range = chatObj:getRange(), r = c.r, g = c.g, b = c.b })
end

return Bubbles
