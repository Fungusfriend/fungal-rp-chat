-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Audible notifications (chat window sound button, or Options > Mods): a short voice cue in the sender's character
-- voice when a message arrives. When the sender is loaded nearby the cue comes from them, so you can tell roughly
-- who spoke and from where; otherwise (faction chat from across the map) it plays at your position.
--   /yell, /yme             "Hey!"
--   /say, /me               a quiet cough
--   /low, /lme, faction,    a quiet "hey"
--   safehouse
--   /whisper, /wme, PMs     "psst"
-- Client only: nobody else hears the cue. Your own messages and /looc, /all, and admin chat play nothing.

require "FungalRPChat/Core"
require "FungalRPChat/Options"
require "FungalRPChat/Profiles"

local FRPC = FungalRPChat
local Options = FRPC.Options

local Notify = {}
FRPC.Notify = Notify

Notify.MIN_GAP_MS = 1000

Notify.CUES = {
    yell = "ShoutHey", yme = "ShoutHey",
    say = "MuffledCough", me = "MuffledCough",
    low = "WhisperHey", lme = "WhisperHey",
    whisper = "WhisperPsst", wme = "WhisperPsst",
}

-- Vanilla chat types (ChatType) that get a cue. say: from other mods; the Shout key's shout already plays a voice.
Notify.VANILLA_CUES = {
    say = "MuffledCough",
    faction = "WhisperHey",
    safehouse = "WhisperHey",
    whisper = "WhisperPsst", -- private messages
}

local lastMs = 0

local function isMe(username)
    local me = getPlayer()
    return me == nil or username == nil or me:getUsername() == username
end

-- Plays <voice prefix><suffix> from the sender, or at the local player when the sender isn't loaded.
function Notify.play(username, suffix)
    if not Options.notify:getValue() or suffix == nil or isMe(username) then return false end
    local me = getPlayer()
    if me:hasTrait(CharacterTrait.DEAF) then return false end
    local now = getTimestampMs()
    if now - lastMs < Notify.MIN_GAP_MS then return false end
    lastMs = now
    local sender = getPlayerFromUsername(username)
    if sender ~= nil and sender ~= me and sender:getCurrentSquare() ~= nil then
        sender:playerVoiceSound(suffix) -- local only; the transmitting variant is transmitPlayerVoiceSound
        return true
    end
    local prefix = FRPC.Profiles.voice(username)
    if prefix == nil then return false end
    me:getEmitter():playVocals(prefix .. suffix)
    return true
end

function Notify.onRelayed(e)
    if e.mine then return end
    local ok, err = pcall(Notify.play, e.u, Notify.CUES[e.s])
    if not ok then FRPC.log("notify: %s", tostring(err)) end
end

function Notify.onVanilla(message)
    local ok, err = pcall(function()
        local chatObj = message:getChat()
        if chatObj == nil then return end
        Notify.play(message:getAuthor(), Notify.VANILLA_CUES[tostring(chatObj:getType())])
    end)
    if not ok then FRPC.log("notify: %s", tostring(err)) end
end

return Notify
