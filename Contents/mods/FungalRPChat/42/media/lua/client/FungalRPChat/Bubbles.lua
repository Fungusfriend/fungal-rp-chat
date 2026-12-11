-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Overhead bubbles, all drawn by Bubbles.draw in the speaker's name colour, on the player object the client has now.
-- In multiplayer the client throws a remote player's object away when it hears nothing from them for 5 s
-- (GameClient.REMOTE_PLAYER_TIMEOUT) and builds a new one when they come back; vanilla keeps drawing on the old one
-- (the stale bubbles Chat Bubble Fix repairs). Looking the player up by username each time avoids that, so this mod
-- doesn't need Chat Bubble Fix. With Chat Bubble Fix on the server too, its repair skips the vanilla bubbles this
-- mod cancels.
--   Relayed messages: say/low/whisper/yell and the /me family. /looc has no bubble.
--   Placeholders: [Distant Conversation] etc. when the speaker is in sight but out of range, or filtered out by
--   Focus Mode / the Focal Speaker.
--   Vanilla say/shout (the Shout key, other mods): vanilla's bubble is cancelled in OnAddMessage and redrawn here.

require "FungalRPChat/Core"
require "FungalRPChat/Text"
require "FungalRPChat/BubbleText"
require "FungalRPChat/Profiles"
require "FungalRPChat/ChatLog"

local FRPC = FungalRPChat
local Text = FRPC.Text
local BubbleText = FRPC.BubbleText

local Bubbles = {}
FRPC.Bubbles = Bubbles

Bubbles.PLACEHOLDER_COLOR = { r = 0.72, g = 0.72, b = 0.72 }

-- Vanilla chat settings for overhead bubbles (SayChat / ShoutChat.getDefaultSettings, build 42). The getters are
-- protected, so the values are copied here. Range is always passed in.
Bubbles.FORMATS = {
    say = { bbcode = true, images = true, icons = true, colors = true, fonts = false, equalizeHeights = true },
    shout = { bbcode = false, images = false, icons = false, colors = false, fonts = false, equalizeHeights = true },
}

-- The player object the client has now for this username, or nil.
function Bubbles.getLivePlayer(username)
    if username == nil or username == "" then return nil end
    if isClient() then
        local p = getPlayerFromUsername(username)
        if p then return p end
    end
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p and p:getUsername() == username then return p end
    end
    return nil
end

-- Draws a bubble over the player the client has now for this username. line is bubble markup (escaped or parsed by
-- the caller); format is "say" or "shout"; c is { r, g, b }. Range and the Deaf trait are applied by the game.
-- Returns true if a player was found.
function Bubbles.draw(username, line, format, range, c)
    local player = Bubbles.getLivePlayer(username)
    if player == nil then return false end
    local fmt = Bubbles.FORMATS[format] or Bubbles.FORMATS.say
    player:addLineChatElement(line, c.r, c.g, c.b, BubbleText.selectFont(line), range, "default",
        fmt.bbcode, fmt.images, fmt.icons, fmt.colors, fmt.fonts, fmt.equalizeHeights)
    return true
end

local function isMuted(username)
    local chat = ISChat.instance
    return chat ~= nil and chat.mutedUsers ~= nil and chat.mutedUsers[username] ~= nil
end

function Bubbles.showPlaceholder(username, streamId)
    local key = FRPC.PLACEHOLDER_KEYS[streamId]
    if key == nil or isMuted(username) then return end
    local c = Bubbles.PLACEHOLDER_COLOR
    Bubbles.draw(username, getText(key), "shout", FRPC.getRange("Visible") + 5, c)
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
        line = BubbleText.parseForBubble(e.t) -- vanilla say markup: *red*, item icons
    end
    Bubbles.draw(e.u, line, loud and "shout" or "say", (FRPC.streamRange(stream) or 20) + 2, c)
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
    Bubbles.draw(author, BubbleText.parseForBubble(message:getText()), kind, chatObj:getRange(), c)
end

return Bubbles
